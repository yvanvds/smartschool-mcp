# Planner

[Back to the overview](../../README.md)

Smartschool's planner: lessons, tests and tasks, appointments and to-do's,
in your own planner and in those of classes, people and rooms. For everyone, without a switch; the
writes work in your own planner only. Planning a lesfiche is on the
[Lesfiches](lesfiches.md#plan_lesfiche) page; the year plans whose lesson
clusters `plan_lesson_cluster` plans are on the
[Lesfiches](lesfiches.md#list_year_plans) page too. Tools that change something
follow the [shared rules](../../README.md#changes-and-approval).

| Tool | What it does | Changes Smartschool? |
| --- | --- | --- |
| [`search_planners`](#search_planners) | Finds the planner of a class, person or room | No |
| [`list_planner`](#list_planner) | Lists what is planned in a period | No |
| [`read_planned_element`](#read_planned_element) | Reads one lesson, assignment, appointment or to-do in full | No |
| [`list_class_assignments`](#list_class_assignments) | Lists the tests and tasks of classes | No |
| [`plan_lesson`](#plan_lesson) | Fills an empty lesson hour with a lesson | Yes, asks approval |
| [`edit_planned_element`](#edit_planned_element) | Changes the name or info of a lesson, assignment or to-do, or an appointment's time and rooms too | Yes, asks approval |
| [`clear_lesson`](#clear_lesson) | Empties a lesson hour again | Yes, asks approval |
| [`plan_assignment`](#plan_assignment) | Plans a test or task in one of your lesson hours | Yes, asks approval |
| [`trash_assignment`](#trash_assignment) | Moves an assignment to the planner's trash | Yes, asks approval |
| [`plan_appointment`](#plan_appointment) | Adds an appointment to your own planner | Yes, asks approval |
| [`trash_appointment`](#trash_appointment) | Moves an own appointment to the planner's trash | Yes, asks approval |
| [`plan_todo`](#plan_todo) | Adds a to-do to your own planner | Yes, asks approval |
| [`mark_todo`](#mark_todo) | Marks an own to-do as done or not done | Yes |
| [`trash_todo`](#trash_todo) | Moves an own to-do to the planner's trash | Yes, asks approval |
| [`plan_lesson_cluster`](#plan_lesson_cluster) | Plans a lesson cluster of a year plan for classes over a period | Yes, asks approval |
| [`list_planned_lesson_clusters`](#list_planned_lesson_clusters) | Lists the planned lesson clusters, in a period or of one cluster | No |
| [`trash_planned_lesson_cluster`](#trash_planned_lesson_cluster) | Moves a planned lesson cluster to the planner's trash | Yes, asks approval |

## Tools

### `search_planners`

Finds the planner of a class, a person or a room by name, with its planner
id for `list_planner` and what the planner says about it: a class's full
name, the class a pupil is listed with. People are pupils and staff alike.

### `list_planner`

Lists what is planned in your own planner, or in that of a class, a person or
a room, in a period (by default today to 7 days ahead), optionally only some
kinds: lessons, assignments, empty lesson hours, planned lesson clusters,
lesson cluster moments (the hours of a planned lesson cluster, each with the
name and id of its planned cluster), appointments (marked private when they
are), your own to-do's (marked done when they are), lesson-free days, other. Per day, one line per element: the time, the
kind, name, course, classes, organiser, rooms and places, and id. A place is
a free text, not a room of the school. At most 200 elements are shown: a class
planner holds a slot for every teacher of every hour, so narrow down the
period for a class.

### `read_planned_element`

Reads one element in full, such as a lesson or an assignment: its public and private info, its
labels, its attachments and weblinks (with when pupils see them), the
learning goals of a lesson (see [Learning goals](goals.md)), for an
assignment when pupils see it, whether it was announced and its status, for
a planned lesson cluster the cluster and year plan it was planned from (by
their ids, for `read_year_plan`) and the lesfiches planned, for a lesson
cluster moment its planned lesson cluster, for an appointment whether it
is private and its one info, and for a to-do whether it is done and its one
info. Each room comes with its planner id; places
(free texts) are listed apart.
Private info is hidden from pupils, but colleagues who can see the element
read it too.

### `list_class_assignments`

Lists the tests and tasks of 1 to 10 classes in a period (by default today to
4 weeks ahead), of everyone who plans them, per day: a weekday without any
reads `no assignments`, so free days show at a glance. It adds the class's
workload limit when the school set one, and the school's assignment types.
Choosing the moment is left to you, with Claude; `plan_assignment` plans the
test.

### `plan_lesson`

Fills an empty lesson hour of your own planner with a lesson: a name, and
optionally public info (what pupils see) and private info, as plain text.
Pupils of the hour's classes see the name and public info at once. Asks for
approval; Claude shows you every hour (date and time, class, course, name and
info) first, and one confirmation for a week's list is enough. The lesson
gets a new id, which the answer gives.

### `edit_planned_element`

Changes the name, the public info or the private info of a lesson or an
assignment of your own planner, and the learning goals of a lesson (from
[`read_curriculum`](goals.md#read_curriculum); pupils see them); an empty
text empties an info. The goals given replace all of them, and an empty list
clears them; a goal the goal selector does not know is refused. Of an own
appointment it changes the name, the info, the time (`from` and `until`, as
`plan_appointment` takes them), the rooms and the places: `rooms` replaces
its rooms and `places` its places, and an empty list removes them. Asks for
approval. A colleague's element is refused, and so is an appointment with
other participants or organisers, or one that repeats. Of an own to-do it
changes the name and the info; its day and time do not change.

### `clear_lesson`

Empties a lesson hour of your own planner again: the lesson, its name and
info are gone, and the hour is an empty lesson hour with a new id, which the
answer gives. Asks for approval.

### `plan_assignment`

Plans a test, a task or something to bring along in one of your own lesson
hours, for its classes (or some of them): a type of the school's (`KO`,
`Kleine Overhoring`), a name and optional info. It is due at the start of the
hour. Pupils see it at once; it is not announced. Asks for approval; Claude
checks the class's other tests with `list_class_assignments` first, and shows
you the classes, the date and hour, the type, the name and the info. The name
and info can change later with `edit_planned_element`; the date, type and
classes cannot.

### `trash_assignment`

Moves a test or task of your own planner to the planner's trash, where
Smartschool keeps it for 30 days and you can restore it in Smartschool
itself. One with a linked Skore evaluation is refused. Asks for approval.

### `plan_appointment`

Adds an appointment ("Afspraak") to your own planner: anything that is not
a lesson and has no lesson hour, such as an exam supervision or a staff
meeting, at hours (`from` and `until` a date and time) or over whole days
(`from` and `until` a day), with a name and optional info, rooms (by their
planner id from `search_planners`) and places (free texts). A standard
appointment is seen, with its name and info, by everyone who may see your
planner (which people that is depends on the school's settings); a private
one (`private`) is hidden from them. No one is invited or notified. A room
also puts the appointment in that room's planner, where everyone who looks
at the room sees it; no reservation is made. Asks for approval; Claude shows
you the day and hours, the name, the info, whether it is private, and the
rooms and places first. The answer gives the appointment with its id; its
name, info, time, rooms and places change later with
`edit_planned_element`.

### `trash_appointment`

Moves an appointment of your own planner to the planner's trash, where
Smartschool keeps it for 30 days and you can restore it in Smartschool
itself. A colleague's appointment (such as a class council you are in), and
one with other participants or organisers, or that repeats, is refused.
Asks for approval.

### `plan_todo`

Adds a to-do ("Eigen to-do") to your own planner: a task for yourself, such
as reading through report comments, shown in the planner's to-do column on
its day. It has a name, optional info, and a day: at a time (`from` a date
and time, `until` its end, by default 30 minutes later, as in Smartschool)
or for whole days (`from` and `until` a day). No one else is in a to-do,
and no one is invited or notified; unlike an appointment it has no privacy
setting. Whether others who may see your planner see your to-do's was not
checked, so put nothing in one that they must not read. Asks for approval;
Claude shows you the day and time, the name and the info first. The answer
gives the to-do, not done, with its id; its name and info change later
with `edit_planned_element`, its day and time do not.

### `mark_todo`

Marks a to-do of your own planner as done (`done` true), as its check mark
in Smartschool does, or as not done again (`done` false). Like marking
messages read, it can be undone by marking the other way, so Claude marks a
to-do when you ask it to, without asking approval first; it marks only the
to-do's you name. A colleague's to-do is refused.

### `trash_todo`

Moves a to-do of your own planner, done or not, to the planner's trash,
where Smartschool keeps it for 30 days and you can restore it in Smartschool
itself. A colleague's to-do is refused. Asks for approval.

### `plan_lesson_cluster`

Plans a lesson cluster of one of your year plans (by the ids of
[`list_year_plans`](lesfiches.md#list_year_plans) and
[`read_year_plan`](lesfiches.md#read_year_plan)) for classes and a course
over whole days, from `from` to `until` in one school year. The classes (all,
or those `classes` names) and the course are those of one of your own lesson
hours (`hour`, from `list_planner` with `me`, in any week). Unlike
`plan_lesfiche`, which copies a lesfiche into a lesson, a planned cluster
stays linked to its cluster. In the period, the planner shows the lesson
hours of those classes and that course in your planner as lesson cluster
moments, and **pupils see them at once**. Asks for approval; Claude shows
you the cluster, the classes, the course and the days first. The answer
gives the planned cluster with its id.

### `list_planned_lesson_clusters`

Lists the lesson clusters planned in your own planner: those in a period
(by default today to the end of the school year), or, with `year_plan` and
`cluster`, where that cluster was planned. One line each: the cluster's
name, the first and last day, the course, the classes and the id.

### `trash_planned_lesson_cluster`

Moves a planned lesson cluster of your own planner to the planner's trash,
where Smartschool keeps it for 30 days and you can restore it in Smartschool
itself. Pupils no longer see its moments, and the lesson hours show as they
were; the cluster in the year plan stays. A single moment cannot be
trashed: only the whole planned cluster. Asks for approval.

## How it works

### How `search_planners` works

It searches with the planner's own search (the library's
`searchCalendars`). Each hit is listed with its kind (class, person, room),
its name, what the planner says about it (a class's full name, a
co-account's "Interimaris van …", the class a pupil is listed with) and its
planner id, like `group/4069_4256`, `user/4069_218_0` or
`location/4069_<id>`, which `list_planner` takes. People are pupils and staff
alike: the planner's answer does not tell them apart. A hit of another kind
is shown without a planner id.

### How `list_planner` works

The planner is `me`, the default, or a planner id; the period is `from` and
`until`; `types` takes lessons, assignments, empty lesson hours, planned
lesson clusters, lesson cluster moments, appointments, to-do's (`todos`),
lesson-free days and other (other holds every kind not named, such as
excursions). The planner is asked only for lessons, assignments, empty
lesson hours and to-do's (`planned-to-dos`: the request of the library's
`getToDos`, with which the planner's web client fills its to-do column,
tried live in dartschool#267); for any other kind every type is read and the
kinds asked for are kept (asking the planner for appointments, lesson-free
days or the lesson cluster types was never tried live). Without `types` the
to-do's come with the rest: the planner lists them among every type.

Per day, in date order, one line per element: the time (`10:20–11:10`, or
`08:30 (deadline)` for an assignment), the kind (lesson, an assignment with
its type, such as `KO Kleine Overhoring`, empty lesson hour, planned lesson
cluster, lesson cluster moment, appointment (the planner's
`planned-meetings`: an own one, or a class council others planned, with
`(private)` when `PlannedElement.isPrivate` says so), to-do (the planner's
`planned-to-dos`, with `(done)` when `PlannedElement.isResolved` says so),
lesson-free day, or
the planner's type name of any other type, such as
`planned-excursions`), name, course, classes, organiser (left out in the
user's own planner), rooms and places, and the element id. A location of the
planner is a room of the school (`room 101`), or a text location
(`PlannerLocation.isText`, dartschool#268), a free text the planner's
location picker takes, which has no planner of its own: it is worded as a
place (`room 101, place Sporthal`), not as a room (#237). The header counts the
elements by those kinds. A lesson-free day can run over several days (the
autumn holiday seen live was one element of a week) and is listed on the day
it starts. A class planner holds a timetable slot for every teacher of every
hour (32 in one week of a class seen live), so at most 200 elements are
shown, with a note on how to narrow down; the request itself may span a
school year.

The header names a planner other than `me` from the elements read (the
class, person or room they name). When nothing is planned there and no
element read names it, the planner is looked up by its id with the library's
`getCalendar` (one more request, which only reads): the header names it as
the lookup does, and marks a person the planner counts as deleted. The
planner answers a room it does not have, and a group its search does not
offer, as an empty planner, without an error; when the lookup does not know
the id, the answer says so, and to check the id with `search_planners`. When
the lookup fails, a note says that the planner could not be named, with the
details in the server log. The planner answers a person or class it does not
have with HTTP 500, an error that does not say why: on a 500 for a planner
other than `me`, the planner is looked up the same way, and when the lookup
does not know the id either, the answer says that the planner's search
offers no class, person or room with that id, and to check it with
`search_planners`, rather than to try again. When the lookup names the
planner, or fails too, the planner's error stays.

### How `read_planned_element` works

It reads the element by its id: what its list line says, plus its public and
private info as plain text (through `htmlToText`, never raw HTML), its
labels, its attachments and weblinks (one line each, with when pupils see
it, counted from the lesson or the assignment), and for an assignment from
when pupils see it, whether it was announced and its status. Colleagues who
can see the element read its private info too (dartschool#84). The labels,
attachments and weblinks are the library's typed lists (dartschool#98; seen
live with a planned lesfiche's attachments and weblink, #117), and every
element is read by its type name, also one of a type the library does not
know (`getPlannedElement` with `typeName`, dartschool#99). Each room is named
with its planner id (`101 (location/4069_<id>)`), which `list_planner` and
an appointment's `rooms` take, and the places are a line of their own. An
appointment has a `Privacy` line (`standard` or `private`), and one info
(`Info`: the planner keeps its `info` as its public info), without the lines
about pupils. A to-do has a `Done` line (`yes` or `no`, from its
`resolvedStatus`) and one info too: the planner gives it only a public info
(dartschool#267).

The learning goals the element stores (`PlannedElementDetail.goals`,
dartschool#226: `id`, `leerplanId`, `type` each) are named by the goal
selector, opened for the planner (`GoalService.resolve` at
`GoalLocation.plannerLessonContent`, dartschool#222, #186), one line each:
the curriculum, the headings above the goal, its number and text, and the
three fields it is stored with. A goal the selector does not name is shown by
those fields and said to be unknown; when the selector cannot name them at
all, they are shown by their fields with a note, and the element is still
read. A lesson without goals reads `Goals: none`; another element shows the
line only when it has goals. An element without goals sends no request to
the selector. See [How the goals of a lesfiche or a lesson are
named](goals.md#how-the-goals-of-a-lesfiche-or-a-lesson-are-named).

### How `list_class_assignments` works

`classes` takes 1 to 10 planner ids such as `group/4069_4256`; the period is
`from` and `until`. The assignments are read in one request (the library's
`getAssignmentsOfGroups`, the planner's workload view). Per day, in date
order, one line per assignment as `list_planner` writes it; a Saturday or
Sunday is listed only when something falls on it. When the school set a
workload limit for a class (`getWorkloadSchedule`, a limit of 0 or more),
the answer gives it with the planner's own figure for the days it is not 0,
such as `6A1: limit 2 per day (soft); 2026-10-06 is at 2`; the figures are
not interpreted (at the school seen live every class had `Geen limiet`, and
every weight was 0). The school's assignment types are read once per session
(`getAssignmentTypes`). The tool only reads.

### How `plan_lesson` works

The `hour` is an id `planned-placeholders/…` from `list_planner` with `me`;
the lesson takes a `name`, and optionally `public_info` and `private_info`,
written as plain text (the library's `planLesson`, dartschool#87). The
server turns the text into the HTML the planner's own editor makes
(`plainTextToHtml`: a `<p>` per paragraph, `<br />` per line break),
escaping `&`, `<` and `>`. Quotes stay as they are: they are not markup in
text content, and the planner keeps them as quotes (it answers `&quot;` and
`&#39;` as `"` and `'`, seen live in #72). The HTML sent is then the info as
the planner keeps it.

The tool is marked destructive, so Claude Desktop asks for approval every
time, and Claude is told to show the user every hour and wait for the user's
confirmation first, with one call per hour. The library reads the hour
again and refuses, before sending anything, an hour that is not the user's
own, or that the planner does not let the user fill; an hour that was filled
since it was listed is gone under its id. It sends the fill once, never
again after logging in again. The result gives the lesson as saved and its
new id (the hour's id is gone), and says that `list_planner` can show the
old state for a few seconds while `read_planned_element` is up to date at
once.

### How `edit_planned_element` works

It changes `name`, `public_info` and/or `private_info` (plain text, as
`plan_lesson`), and for a lesson `goals` (`{id, leerplanId, type}` as
`read_curriculum` shows them), by the element's id (`renameElement`,
`changePublicInfo`, `changePrivateInfo`, `changeGoals` of dartschool#226, in
that order). Marked destructive and idempotent: each change sets a value,
and the library sends nothing for a value the element already has. It
compares an info as HTML (since flutter_smartschool 0.4.1): the same text
and markup, written another way (`<br>` and `<br />`, `&quot;` and `"`), is
the same info. The result says "already had the value given" (or "Nothing
to change") exactly when the library sent nothing: `_Field.has` compares an
info with the library's own comparison, `PlannerService.sameInfo` (public
since flutter_smartschool 0.4.8, dartschool#250; #222, #223). The goals
are checked with the goal selector (at `GoalLocation.plannerLessonContent`)
before any change is sent, and the answer names them, as
`read_planned_element` does, when they were among the changes; goals for an
assignment are refused before anything is sent (the library has not tried
them). See [How goals are set](goals.md#how-goals-are-set). The library refuses a colleague's element, or a change the
planner does not allow, before sending it. When one change fails after
another was saved, the answer says which were saved.

Of an own appointment (#237) it changes the name and the info (`public_info`)
with the same edits, and after them the time (`from` and `until`,
`rescheduleMeeting`) and the locations (`rooms` and `places`,
`changeMeetingLocations`, dartschool#266 and #268), in that order.
`private_info` and `goals` for an appointment, and the time, rooms and
places of any other element, are refused before anything is sent. The
locations it gets are worked out once, from the appointment as first read:
`rooms` replaces its rooms and keeps its places, `places` the other way
round; a room it has is sent as the planner gave it, a new one as
`plan_appointment` sends it. The library compares the period (the same
moments, or whole days from the same first to the same last day, whatever
the planner's own hours of a whole day) and the locations (a room by its
platform and id, a place by its text, in any order) and sends nothing when
they are the same; the result says so the same way (`isInOwnPeriod`,
`sameLocations`). The library refuses an appointment that reaches others
(other participants, invite statuses or organisers, another calendar than
the own) or repeats, for every change.

Of an own to-do (#238) it changes the name and the info (`public_info`)
with the same edits (`renameElement` and `changePublicInfo` at
`planned-to-dos/…`, dartschool#267). `private_info`, `goals`, and the time,
rooms and places of a to-do are refused before anything is sent: a to-do
has only a public info, and the library does not reschedule one. Whether it
is done changes with `mark_todo`.

### How `clear_lesson` works

It empties the hour with `clearLesson`. Marked destructive. The library
refuses a colleague's lesson, and a lesson the planner lets the user trash
or delete (one outside the timetable, which it does not clear), and sends
the clear once.

### How `plan_assignment` works

It plans the assignment in `hour` (an empty lesson hour or a lesson from
`list_planner` with `me`) with the library's `planAssignment`
(dartschool#89): of a `type`, by abbreviation or name, matched against the
school's types (read once per session; one that matches none is an error
that lists them), with a `name` and optionally `public_info` and
`private_info` (plain text, as `plan_lesson`). The server reads the hour's
detail and takes from it the classes (all of them, or those `classes` names,
by name or planner id; a class that is not the hour's is an error), the
course (the first), the rooms and the period: the assignment is due at the
start of the hour and runs to its end, and the hour itself stays as it is.
The library's create takes no hour, so the server refuses an hour that is
not the user's own, and one without classes or a course, before sending
anything. Smartschool's "aankondigen" is not offered.

Marked destructive, not idempotent: Claude is told to check the class's
other tests with `list_class_assignments` first, to show the user the
classes, the date and hour, the type, the name and the info, and to wait for
the user's confirmation. The library checks the type against the school's
types again; when the school no longer has it (the types changed since the
session read them), the error lists the types that check read (the
library's refusal carries them, dartschool#119), and every tool on the
session takes them, without reading them again. The library sends the
create (`POST planned-assignments/blanco?waitForRefresh=true`, answered
`201`) once. The result gives the assignment as saved, with its id.

### How `trash_assignment` works

It moves the assignment (`id`) with `trashAssignment` (dartschool#89). The
tool restores nothing and never deletes for good. Marked destructive, not
idempotent; Claude is told to say that it can be restored. The library reads
the assignment again and refuses, before sending anything, a colleague's
assignment, one the planner does not let the user trash (`canUserTrash`) and
one with a linked Skore evaluation; it sends the trash once, and confirms it
by reading the assignment again (the planner answers `404`).

### How the own appointments work

`plan_appointment` adds the appointment with the library's `planMeeting`
(dartschool#266, #268; `POST planned-meetings/`, answered `201`), as the
planner's web client makes one: in the user's own calendar only, without
participants, organisers, repeats or reservations, with the default icon.
`from` and `until` are a date and time each (those hours; `until` after
`from`), or a day each (whole days; `until` by default the day of `from`,
not before it), never one of each (`ownPeriodArguments`, in
`planner_writes.dart`, which `edit_planned_element` uses too). The library
sends whole days from `00:00:00` of the first to `23:59:59` of the last; the
planner keeps them at its own hours (`08:00` to `08:30`). `private` sends
the privacy `private` (the form's "Privé"), otherwise `standard`; who sees
which is in the tool's description (`appointmentVisibility` in
`appointments.dart`): a standard appointment is seen by those who may see
the user's planner, a private one is hidden from them, and a room puts it in
the room's planner too (seen live, dartschool#268), where whether others see
a private appointment's name was not tried.

A room is passed by its planner id (`location/4069_<id>`, from
`search_planners` or `read_planned_element`), and looked up with the
library's `getCalendar` (it only reads): one the lookup does not know is
refused before anything is sent, as the planner answers a room it does not
have as an empty planner. A room from the lookup goes out by its id and
platform, without the school's name (`platformlName` empty), which the
search does not give; only rooms of the own timetable, with that name, were
tried live (dartschool#271). A place is a free text of at most 255
characters (`PlannerLocation.text`). The create is sent once, never again
after logging in again; one the planner does not confirm is reported as
maybe saved, and Claude is told to list the own planner of that day
(`types` appointments) first. Marked destructive, not idempotent: a second
call adds a second appointment. Extra participants (the planner sends them
an invite), a change of the privacy and repeats are not offered.

`trash_appointment` takes a `planned-meetings/…` id only (a lesson, an
assignment or another element is refused with what to use instead), reads
it, and moves it with `trashMeeting`, which refuses, before sending
anything, a colleague's appointment, one the planner does not let the user
trash (`canUserTrash`), and one that reaches others or repeats; it sends the
trash once, and confirms it by reading the appointment again (`404`). Marked
destructive, not idempotent. `trash_assignment` and `trash_appointment`
share the flow (`trashOwnElement` in `planner_writes.dart`).

### How the own to-do's work

`plan_todo` adds the to-do with the library's `addToDo` (dartschool#267;
`POST planned-to-dos/`, answered `201`), as the planner's web client makes
one: in the user's own planner, without organisers, participants, courses,
weblinks or reservations, with the web client's icon (`icon_fill_flag`) and
colour (`tangerine-500`); the planner makes the user its only organiser.
`from` and `until` are read as for an appointment (`ownPeriodArguments`),
except that `until` may be left out for a time: it is then 30 minutes after
`from` (`PlannerService.defaultToDoDuration`, the web client's). Whole days
go out from `00:00:00` of the first to `23:59:59` of the last, which the
planner keeps for a to-do. A to-do has no privacy of its own, and whether
another account sees it in the user's planner was not tried; the tools'
descriptions say so (`todoVisibility` in `todos.dart`). The create is sent
once, never again after logging in again; one the planner does not confirm
is reported as maybe saved, and Claude is told to list the own planner of
that day (`types` todos) first. Marked destructive, not idempotent: a second
call adds a second to-do. Rescheduling, the icon and colour, pinning,
reminders, a to-do linked to a lesson or an assignment, and the user's
to-do settings are not offered (the library does not cover them).

`mark_todo` takes a `planned-to-dos/…` id only, reads it, and marks it with
`resolveToDo` (`done` true) or `unresolveToDo` (`done` false): `POST
planned-to-dos/{platformId}/{id}/resolve` or `.../unresolve`, without a
body. The library reads the to-do again and refuses, before sending
anything, a colleague's to-do and one the planner does not let the user mark
(`canUserResolve`), and sends nothing when the to-do is in that state
already: the result then says "Nothing to change". A mark sets a state, and
the library retries it once after logging in again. Like `mark_messages`,
the tool is marked idempotent and not destructive: a mark is undone by
marking the other way, so Claude Desktop does not ask approval for it, and
Claude is told to mark only what the user asked. A mark the planner does
not confirm is reported as maybe saved, with the `Done` line of
`read_planned_element` to check.

`trash_todo` takes a `planned-to-dos/…` id only (a lesson, an assignment or
an appointment is refused with what to use instead), reads it, and moves it
with `trashToDo`, which refuses, before sending anything, a colleague's
to-do and one the planner does not let the user trash (`canUserTrash`); it
sends the trash once, and confirms it by reading the to-do again (`404`).
Marked destructive, not idempotent. It shares the flow of
`trash_assignment` and `trash_appointment` (`trashOwnElement` in
`planner_writes.dart`).

### How the planned lesson clusters work

The three tools use the library's `PlannerService` (dartschool#230, #196;
part 2 of #191). A planned cluster is a `planned-lesson-clusters` element
over whole days (`00:00:00` of the first day to `23:59:59` of the last); in
its period the planner turns the lesson hours of its classes and course in
the own planner into `planned-lesson-cluster-moments` elements, which
`list_planner` lists instead of the empty lesson hours, each naming its
planned cluster (`plannedLessonClusters`). `read_planned_element` reads a
planned cluster as a `PlannedLessonCluster`: the cluster and year plan it is
linked to (`lessonCluster`) and the lesfiches the planner planned of its
content (`plannedContent`, by name in order).

`plan_lesson_cluster` first reads, in a session action of its own, the
user's year plans (`getTeachingAssignments`; an unknown year plan or cluster
is refused with the ones there are) and the hour, whose classes and first
course it takes; an hour that is not the user's own, or without a course, is
refused (the library's plan takes no hour). The days are checked before
anything is sent: a day only (no time), `until` not before `from`, and both
in one school year (1 September to 31 August), as the library checks them.
Then `planLessonCluster` reads the cluster (`getCluster`: one the Lesfiches
module answers with `404` is refused, `unknownLessonCluster`) and sends the
plan (`POST planned-lesson-clusters/`) once. Marked destructive and not
idempotent: a second call plans the cluster a second time. A plan the
planner does not confirm is reported as maybe planned, and Claude is told to
check with `list_planned_lesson_clusters` (`year_plan` and `cluster`) first.

`list_planned_lesson_clusters` reads `getPlannedLessonClusters` (a period of
days, the own planner) or `getPlannedLessonClustersOf` (the cluster, found in
the year plan first). Both give the planner's short form, without the link
or the content: `read_planned_element` reads the rest. `from` and `until`
cannot go with `year_plan` and `cluster`.

`trash_planned_lesson_cluster` takes a `planned-lesson-clusters/…` id only
(a moment is refused, with where to find its planned cluster), reads it, and
moves it with `trashPlannedLessonCluster`, which refuses a colleague's
planned cluster and one the planner does not let the user trash
(`canUserTrash`), sends the trash once, and confirms it by reading it again
(`404`). Marked destructive, not idempotent.

### The planner writes

For the fourteen planner writes (`plan_lesson`, `edit_planned_element`,
`clear_lesson`, `plan_lesfiche`, `save_lesson_as_lesfiche`,
`plan_assignment`, `trash_assignment`, `plan_appointment`,
`trash_appointment`, `plan_todo`, `mark_todo`, `trash_todo`,
`plan_lesson_cluster`, `trash_planned_lesson_cluster`), a
write that went out without the planner confirming it
(`SmartschoolPlannerSaveUnconfirmedError`) is reported as maybe saved, with
what to read to check it, and Claude is told not to call the tool again for
it, as for a message whose send Smartschool did not confirm (for a new
assignment: the class's assignments, with `list_class_assignments`; for a
new appointment or to-do: the own planner, with `list_planner`). A
session that Smartschool refused for a fill, a clear, a create or a trash
means the write was not carried out: the session repeats the call, which
reads the element again (a lesson hour filled meanwhile is gone, so nothing
is sent).

### Helpers and tests

Planner helpers for later tools live in `lib/src/planner/` (the helpers of
the Lesfiches module live there too: see [Lesfiches](lesfiches.md#helpers-and-tests)).
In `planner_access.dart`: `withPlanner`, which runs an action on the session
and turns the planner's errors into `ToolError`s (`plannerToolError`: an
element that is gone or got a new id, an answer the server cannot use of the
planner or of the Lesfiches module, whose details go to the log only, and a
request the library refused before sending it), and `withPlannerClient`, the
same with the client itself, for a tool that also needs the Lesfiches
module; the planner ids (`PlannerRef`, `me` or `user/…`, `group/…`,
`location/…`, and `formatPlannerId`); the compound element id
`<plannedElementType>/<platformId>/<id>` (`PlannedElementRef`, which also
reads an element's detail); the `classes` argument, 1 to a maximum of class
planner ids (`classPlannersArgument`); the `from` and `until` arguments with
a default period (`plannerPeriodArguments`); and the school's assignment
types, read once per session (`AssignmentTypes.of`), and replaced by those
the library's check read when it refused a type the school no longer has
(`replace`).

In `planner_format.dart`: dates and times in the time of this PC, a period
(`formatPlannerPeriod`), the kind and time of an element, an assignment type
(`formatAssignmentType`), one line per element (`formatElementLine`), an
element in a few words for a write's result (`formatElementSummary`),
elements per day (`elementsByDay`), the rooms and places of an element
(`elementRooms`, `elementPlaces`, `elementLocations`), an appointment's
privacy (`formatPlannerPrivacy`), whether a to-do is done
(`formatToDoDone`) and whether a type has one info (`hasSingleInfo`), an
element's detail
(`formatElementDetail`), and a planned lesson cluster's line and content
(`formatPlannedClusterLine`, `plannedClusterContent`, `momentClusters`). In
`planned_lesson_clusters.dart`: the `hour`, day and period arguments of
`plan_lesson_cluster` (`clusterHourArgument`, `clusterDayArgument`,
`clusterPeriodArguments`, `schoolYearEnd`) and the answers of
`list_planned_lesson_clusters`.

In `planner_writes.dart`, for the tools that change the planner: the info
text Claude writes as HTML (`plainTextToHtml`), the `hour` argument
(`emptyHourArgument`), the fill of an empty lesson hour with its result
(`fillLessonHour`, which takes the library call that fills, so a lesfiche
can be planned the same way, and a lesson replaced by one), the goals of
what a write just made, named in a session action of their own
(`nameGoalsAfterWrite`), the lesson hour, the classes and the type of a
new assignment (`lessonHourArgument`, `lessonHourClassesArgument`,
`lessonHourClasses`, `assignmentTypeArgument`), the check that a lesson hour
is the user's own (`refuseUnlessOwnHour`), the period of an element without
a lesson hour (`ownPeriodArguments`, `formatOwnPeriod`, `isInOwnPeriod`),
the move of an own element to the trash (`trashOwnElement`),
`withPlannerWrite` (`withPlanner`, with a note that nothing changed on an
error), and the result of a write the planner did not confirm
(`plannerWriteNotConfirmed`). In `appointments.dart`: the own appointments'
id, `rooms` and `places` arguments (`appointmentArgument`, `roomsArgument`,
`placesArgument`), the locations an appointment gets
(`appointmentLocations`, `sameLocations`), and who sees an appointment
(`appointmentVisibility`). In `todos.dart`: the id of an own to-do
(`todoArgument`) and who can see one (`todoVisibility`).
`plannerToolError` says why the library refused a write
(`SmartschoolPlannerWriteRefusedError`) in the tools' own words, from its
reason (`PlannerWriteRefusalReason`, dartschool#100): the element by its
kind, name, day, time, classes and course, who organises a colleague's
element, which capability the planner does not set, and what to do next
(`list_planner`, `list_lesfiches`, or Smartschool itself). The library's
message, written for a developer, goes to the log only. Its switch has no
default, so a reason a later version of the library adds fails the build.

The tests run against a fake planner (`test/support/fake_planner.dart`),
built from dartschool's anonymised captures of the live planner and its
workload view, which carries out the writes of dartschool#87 (fill, rename,
change of the info, clear), the plan of a lesfiche of dartschool#88, and the
create and the trash of an assignment of dartschool#89 as the live planner
did, and plans, lists and trashes a lesson cluster with the requests of
dartschool#230 (its empty lesson hours of the classes and course become
moments, and come back with the trash), and makes, moves, relocates and
trashes an own appointment with the requests of dartschool#266 and #268
(a room puts it in the room's planner; a whole day is kept at `08:00` to
`08:30`), and makes, marks, changes and trashes an own to-do with the
requests of dartschool#267, in the shape of its captures (the list without
the info, the detail with only a public info); the fake year plans
(`test/support/fake_year_plans.dart`) list where a cluster was planned. The
tests of the planned clusters are in
`test/planned_lesson_cluster_tools_test.dart`, those of the appointments in
`test/planner_appointment_tools_test.dart`, those of the to-do's in
`test/planner_todo_tools_test.dart`. The same fake serves the Lesfiches module (see
[Lesfiches](lesfiches.md#helpers-and-tests)).
