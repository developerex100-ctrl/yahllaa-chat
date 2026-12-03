import 'package:general/src/core/base/slots.dart';

/// Whether the ranking screen can be reached right now: the ranking feature is
/// installed (it registered its home action) and the server has not closed it.
/// Buttons and cards that open the ranking screen draw only when this is true,
/// so a build without the feature, or a closed feature, never shows an entry
/// that leads to a route nobody answers.
bool get rankingEntryVisible =>
    homeActions.visible().any((a) => a.id == 'ranking');
