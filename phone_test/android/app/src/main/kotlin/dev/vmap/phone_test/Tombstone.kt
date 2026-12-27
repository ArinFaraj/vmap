package dev.vmap.phone_test

/// Reads what matters of the trace Android keeps of a native crash, a protocol
/// buffer message laid out by tombstone.proto in Android's debuggerd.
object Tombstone {
    fun read(bytes: ByteArray): List<String> {
        val all = Message(bytes)
        val crashed = all.number(6)
        val thread = all.messages(16).firstOrNull { it.number(1) == crashed }?.messages(2)?.firstOrNull()
        val signal = all.messages(10).firstOrNull()
        val frames = thread?.messages(4).orEmpty()
        val flutter = frames.firstOrNull { it.text(6).endsWith("libflutter.so") }?.text(8)
        return listOfNotNull(
            signal?.let { "${it.text(2)} ${it.text(4)} at 0x${it.number(9).toString(16)}, thread ${thread?.text(2)}" },
            all.text(14).takeIf { it.isNotEmpty() }?.let { "abort: ${it.trim().take(300)}" },
            all.messages(15).firstOrNull()?.text(1)?.let { "cause: $it" },
        ) + frames.take(24).mapIndexed { i, f ->
            val name = f.text(4)
            "#$i ${f.number(1).toString(16)} ${f.text(6).substringAfterLast('/')}" +
                if (name.isEmpty()) "" else " ${name.take(120)}+${f.number(5)}"
        } + listOfNotNull(flutter?.let { "libflutter build $it" }) +
            all.messages(18).flatMap { it.messages(2) }.filter { it.number(4) >= 5 }.takeLast(15)
                .map { "log ${it.text(5)}: ${it.text(6).trim().take(240)}" }
    }

    private class Message(private val bytes: ByteArray) {
        private val fields = mutableListOf<Pair<Int, Any>>()
        private var at = 0

        init {
            while (at < bytes.size) {
                val tag = varint()
                val value: Any = when ((tag and 7).toInt()) {
                    0 -> varint()
                    1 -> skip(8)
                    2 -> skip(varint().toInt())
                    5 -> skip(4)
                    else -> error("no such kind")
                }
                fields += (tag ushr 3).toInt() to value
            }
        }

        private fun varint(): Long {
            var value = 0L
            var shift = 0
            while (true) {
                val b = bytes[at++].toLong()
                value = value or ((b and 127) shl shift)
                if (b >= 0) return value
                shift += 7
            }
        }

        private fun skip(length: Int): ByteArray = bytes.copyOfRange(at, at + length).also { at += length }

        fun number(field: Int): Long = fields.firstOrNull { it.first == field }?.second as? Long ?: 0

        fun text(field: Int): String =
            (fields.firstOrNull { it.first == field }?.second as? ByteArray)?.decodeToString() ?: ""

        fun messages(field: Int): List<Message> =
            fields.filter { it.first == field }.mapNotNull { (it.second as? ByteArray)?.let(::Message) }
    }
}
