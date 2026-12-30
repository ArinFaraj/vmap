const _without = String.fromEnvironment('WITHOUT');
bool leftOut(String part) => _without.split('-').contains(part);
