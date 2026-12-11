import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../tools/server_tool.dart';
import '../uploads/local_files.dart';
import 'planner_access.dart';

// The user's own appointments ("Afspraak" in the planner's `+` menu, the
// planner's `planned-meetings`, #237): `planMeeting`,
// `rescheduleMeeting`, `changeMeetingLocations` and `trashMeeting` of
// `PlannerService` (dartschool#266, #268). Shared by `plan_appointment`,
// `trash_appointment` and `edit_planned_element`.
//
// An appointment of the library's create is in the user's own calendar only,
// without participants, organisers or repeats. Its locations are rooms of
// the school, which put it in the room's planner too, and places: a free
// text, which has no planner.

/// Who sees an appointment, for the descriptions of the tools that make or
/// change one: as the planner's web client makes it (the library sends the
/// same request), which no one is invited to.
const appointmentVisibility =
    'A standard appointment is seen, with its name and info, by everyone '
    'who may see your planner in Smartschool (which people that is depends '
    'on the school\'s settings); a private one (private) is hidden from '
    'them. No one is invited or notified. A room (rooms) also puts the '
    'appointment in that room\'s planner, where everyone who looks at the '
    'room sees it (whether they see the name of a private appointment there '
    'was not checked); no reservation is made. A place (places) is a free '
    'text, shown with the appointment only.';

/// The longest text of a place: the planner's web client's limit for a text
/// location (dartschool#268), which the library refuses beyond.
const maxPlaceLength = 255;

/// [value], the argument [name] of a tool, as the id of an appointment as
/// `list_planner` prints it: `planned-meetings/4069/<id>`.
///
/// Throws a [ToolError] that says what [value] is for anything else (a
/// lesson, an assignment, an id that is not an element id), so that it never
/// goes into a request.
PlannedElementRef appointmentArgument(Object? value, {String name = 'id'}) {
  final id = PlannedElementRef.parse(value, name: name);
  if (id.type == PlannedElementType.meeting) return id;
  final what = switch (id.type) {
    PlannedElementType.lesson =>
      'a lesson, not an appointment: empty its lesson hour with clear_lesson',
    PlannedElementType.assignment =>
      'an assignment, not an appointment: move it to the trash with '
          'trash_assignment',
    PlannedElementType.placeholder =>
      'an empty lesson hour, not an appointment',
    PlannedElementType.toDo =>
      'a to-do, not an appointment: move it to the trash with trash_todo',
    _ => 'a ${id.typeName}, not an appointment',
  };
  throw ToolError(
    '$name must be an appointment of your own planner, like '
    'planned-meetings/4069/…; $id is $what. $nothingSent',
  );
}

/// [value], the optional list argument [name] of a tool, as the planners of
/// rooms, each by its planner id as `search_planners` prints it
/// (`location/4069_<id>`); null when it is absent, and empty for an empty
/// list (no rooms). Without duplicates, in the order given.
///
/// Throws a [ToolError] for an item that is not the planner id of a room (a
/// room's name, a class's or a person's planner), so that it never goes into
/// a request.
List<PlannerCalendar>? roomsArgument(Object? value, {String name = 'rooms'}) {
  if (value == null) return null;
  final rooms = <PlannerCalendar>[];
  for (final item in value is List ? value : [value]) {
    final room = _roomPlanner(item);
    if (room == null) {
      throw ToolError(
        'each item of $name must be the planner id of a room as '
        'search_planners shows it, like location/4069_<id> (search the room '
        'by its name or number first); '
        '${item is String ? '"$item"' : '$item'} is not. A place that is not '
        'a room of the school goes in places, as a free text. $nothingSent',
      );
    }
    if (!rooms.contains(room)) rooms.add(room);
  }
  return rooms;
}

/// The room planner [item] names, or null when it names none.
PlannerCalendar? _roomPlanner(Object? item) {
  // An empty text would be "me".
  if (item is! String || item.trim().isEmpty) return null;
  try {
    final calendar = PlannerRef.parse(item).calendar;
    if (calendar == null || calendar.type != PlannerCalendarType.location) {
      return null;
    }
    // The platform, a number that fits (see [appointmentLocations]).
    final platform = calendar.id.substring(0, calendar.id.indexOf('_'));
    return int.tryParse(platform) == null ? null : calendar;
  } on ToolError {
    return null;
  }
}

/// [value], the optional list argument [name] of a tool, as places: free
/// texts such as `Eetzaal 2`, without the white space around them; null
/// when it is absent, and empty for an empty list (no places). Without
/// duplicates, in the order given.
///
/// Throws a [ToolError] for an item that is not a text with something in
/// it, or longer than [maxPlaceLength] characters, so that it never goes
/// into a request.
List<String>? placesArgument(Object? value, {String name = 'places'}) {
  if (value == null) return null;
  final places = <String>[];
  for (final item in value is List ? value : [value]) {
    final text = item is String ? item.trim() : '';
    if (text.isEmpty) {
      throw ToolError(
        'each item of $name must be a place as a text, like Eetzaal 2; '
        '${item is String ? '"$item"' : '$item'} is not. $nothingSent',
      );
    }
    if (text.length > maxPlaceLength) {
      throw ToolError(
        'a place holds at most $maxPlaceLength characters, and "$text" has '
        '${text.length}. $nothingSent',
      );
    }
    if (!places.contains(text)) places.add(text);
  }
  return places;
}

/// The locations an appointment gets: [rooms] (planner ids,
/// [roomsArgument]) and [places] (texts, [placesArgument]), each in place
/// of those of its kind in [current] (the locations the appointment has),
/// or, when null, those of [current] of that kind.
///
/// A room [current] has already is taken as the planner gave it. Another is
/// looked up by its planner id with the planner's lookup
/// ([PlannerService.getCalendar], which only reads), for its name, and
/// given to the library by its id and platform, as a room that the
/// planner's search found: the search does not give the school's name that
/// the planner gives with a room ([PlannerLocation.platformName]), so it
/// goes without one. Only rooms of the own timetable, with that name, were
/// tried live (dartschool#268); dartschool#271 asks for a helper and a
/// live try of this one.
///
/// Throws a [ToolError] for a room the lookup does not know: the planner
/// answers the planner of a room it does not have as an empty one, so the
/// id is checked before it goes into a write.
Future<List<PlannerLocation>> appointmentLocations(
  PlannerService planner, {
  required List<PlannerCalendar>? rooms,
  required List<String>? places,
  List<PlannerLocation> current = const [],
}) async {
  final currentRooms = [
    for (final location in current)
      if (!location.isText) location,
  ];
  final currentPlaces = [
    for (final location in current)
      if (location.isText) location,
  ];
  final unknown = <String>[];
  final roomLocations = <PlannerLocation>[];
  for (final room in rooms ?? const <PlannerCalendar>[]) {
    // By its planner id `{platformId}_{id}`, in any case.
    final key = room.id.toLowerCase();
    final known = currentRooms
        .where(
          (location) =>
              '${location.platformId}_${location.id}'.toLowerCase() == key,
        )
        .firstOrNull;
    if (known != null) {
      roomLocations.add(known);
      continue;
    }
    final named = await planner.getCalendar(room);
    if (named == null) {
      unknown.add(formatPlannerId(room));
      continue;
    }
    final separator = room.id.indexOf('_');
    roomLocations.add(
      PlannerLocation(
        id: room.id.substring(separator + 1),
        platformId: int.parse(room.id.substring(0, separator)),
        title: named.name.trim(),
        type: PlannerLocation.roomType,
      ),
    );
  }
  if (unknown.isNotEmpty) {
    throw ToolError(
      'rooms holds ${unknown.join(', ')}, which the planner\'s search does '
      'not offer as ${unknown.length == 1 ? 'a room' : 'rooms'}: check '
      '${unknown.length == 1 ? 'it' : 'them'} with search_planners, or pass '
      'the place as a free text in places.',
    );
  }
  return [
    ...rooms == null ? currentRooms : roomLocations,
    ...places == null
        ? currentPlaces
        : [for (final place in places) PlannerLocation.text(place)],
  ];
}

/// Whether [a] and [b] are the same locations, in any order, as the library
/// compares them before it sends a change of an appointment's locations
/// (and sends nothing when they are): a room by its platform and id, a
/// place by its text.
bool sameLocations(Iterable<PlannerLocation> a, Iterable<PlannerLocation> b) {
  String key(PlannerLocation location) => location.isText
      ? 'text ${location.title.trim()}'
      : 'room ${location.platformId}_${location.id.trim().toLowerCase()}';
  final keysOfA = {for (final location in a) key(location)};
  final keysOfB = {for (final location in b) key(location)};
  return keysOfA.length == keysOfB.length && keysOfA.containsAll(keysOfB);
}
