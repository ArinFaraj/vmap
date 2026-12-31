import 'dart:typed_data';

/// A picture of the map in the page, over the map.
abstract interface class PageStill {
  /// Lays it down by [matrix], as `Canvas.transform` takes one.
  void move(Float64List matrix);

  /// Has it go over [time], and then takes it out of the page.
  void dissolve(Duration time);

  /// Takes it out of the page.
  void remove();
}

/// What shows the map in elements of the page.
abstract interface class ShowsInPage {
  /// The picture the page shows now, over the map, or null where Flutter's
  /// canvas shows it.
  PageStill? still();
}
