# Phone test

A guided check of vmap on a real Android phone, for what a software GPU and an
emulator cannot show. It goes through steps, each with a map and a line on what
to look at, and takes an answer: fine, wrong, a word. The short tour has 7,
those that only a phone can answer for what changed last, and takes three
minutes, the full one has 30. Both end with a long run of seven minutes.

Meanwhile it measures the time of each frame on Flutter's two threads, frames
the GPU was late for, patches without a tile, memory, heat, and the time to
the first picture. The result is one text to copy or share. Nothing is sent
from the app but the map's own requests for tiles.

```sh
phone_test/build.sh [out-folder] [key.jks]
```

builds the checkout it stands in as a release app for arm64 phones. Give it the
same key each time, as a phone takes an update only then. `ABI=android-x64`
builds for an emulator, and `LONG=12` gives each part of the long run 12 seconds.

## By itself

```sh
phone_test/play.py linux
phone_test/play.py android --apk app.apk
```

plays the short tour with nobody there and fetches the result, a picture of each
step and the log. `linux` builds the app for this computer and draws with a
software GPU, so its times say nothing of a phone. `android` plays on the phone
or emulator that is connected, and builds the app when none is given.
`--tour full` plays every step, `--tour 7,14` those two of the full tour, and
`--long 6` gives each part of the long run six seconds.

- Fingers are made in the app: flings, pinches, tilts and a tap on a pin.
- The pictures are taken by the app once a step is measured and its tiles are
  there, so they don't slow the frames that are timed. What shows only while the
  map moves is not in them.
- A step in which the app ends is marked, and the tour goes on with the next.
- The step without a network needs `--flight`, which switches flight mode on and
  off again. On Linux that step and the one that leaves the app are skipped.

- An Android emulator that draws in software can end in "Tilt" or "Quick tilt",
  in about every second try: its own render thread reads outside its memory.
  Leave out steps 5 and 6 there. The cause is not known.

- A tour that ends well says that the app ran and told of no fault, not that the
  map was right. Look at the pictures.

## What it tells

- Every frame and every paint of the map over 50 ms is told with its time.
- Frames are timed as Flutter reports them. The raster time is that of the
  thread and not of the GPU. Of the late frames it says which thread they
  waited for.
- New York, the city over hills and each minute of the long run also tell what
  the map's own paints took, with the ten slowest. Late frames without a slow
  paint waited for something else, such as garbage collection.
- The app asks for the fastest rate of the screen. The system may give less.
- A run the app did not survive goes on where it ended, and the result says
  why Android ended it.
- Each fault is told with its step, its times and the first lines of its stack;
  one of the GPU also with what the app and the driver logged, and a native
  crash with what Android kept of it.
- Memory is also read before the first map, with the first flat and the first
  tilted map at rest, and 10 and 30 seconds after the map is gone: what is there
  without a map is Flutter's and the driver's. Beside each figure stands what
  vmap holds on the GPU. At last a few images are made and freed, to tell
  whether the driver gives memory back.
- The long run has four parts: one city, four cities, the four from above, and
  the four with one frame waiting for the GPU. After each the map stays open and
  still, with nothing on the page changing, and the memory is read four times,
  to tell which use of the GPU makes its driver keep memory and when it gives it
  back. Each reading also sums the driver's mappings in `/proc/self/smaps`.
- Android may keep the process of an app that was left. The app then says so on
  its first page and in the result, as memory does not compare.
- A step that the canvas renderer drew is marked, and says nothing of the GPU
  renderer.
- "Hills switched off" reads the memory before, with and after the hills. "Two
  fonts" changes between two styles whose names differ only in font.
- The camera moves in steps that play by themselves, also where the system asks
  for less motion.

## With taps

`try_on_emulator.sh` goes through a tour on an emulator by its buttons. With `AGAIN=7` it only
leaves the app with a map on the screen and opens it again in the same process,
and prints what stays; `PROFILE=1` and `what_stays.py` name the code that holds
it. On an emulator 25 to 45 MB stay each time over New York. Five sixths of it
are copies of vertex buffers that the emulator's own OpenGL library keeps when
its context ends, so that rest says nothing of a phone.
