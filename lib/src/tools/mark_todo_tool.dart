import 'package:dart_mcp/server.dart';
import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../planner/planner_format.dart';
import '../planner/planner_writes.dart';
import '../planner/todos.dart';
import '../session.dart';
import 'server_tool.dart';

/// `mark_todo`: marks a to-do of the user's own planner (#238) as done, or
/// as not done again (`PlannerService.resolveToDo` and `unresolveToDo`,
/// dartschool#267).
///
/// Like marking messages read, a mark is undone by marking the other way,
/// and a second call with the same mark changes nothing (the library sends
/// nothing for a to-do in that state already): so the tool is not marked
/// destructive, and it is idempotent. The library reads the to-do again and
/// refuses a colleague's to-do, and one the planner does not let the user
/// mark, before sending anything.
ServerTool markTodoTool(SmartschoolSession session) => ServerTool(
  definition: Tool(
    name: 'mark_todo',
    title: 'Mark a to-do in the Smartschool planner done or not done',
    description:
        'Marks a to-do of the user\'s own Smartschool planner as done (done '
        'true), as its check mark in the planner\'s to-do column does, or as '
        'not done again (done false), by the id list_planner or plan_todo '
        'gives. Marking can be undone: mark the to-do the other way. When the '
        'user asks you to tick off a to-do ("vink rapportcommentaren nalezen '
        'af"), mark it with this tool. Do not mark to-do\'s the user did not '
        'ask about. Only the user\'s own to-do\'s can be marked; list_planner '
        'shows them as to-do, with "(done)" when they are done. The result '
        'gives the to-do as saved. If the result says the mark may or may '
        'not have been saved, check the to-do with read_planned_element and '
        'tell the user.',
    inputSchema: Schema.object(
      properties: {
        'id': Schema.string(
          description:
              'The id of a to-do of your own planner, as list_planner shows '
              'it, like planned-to-dos/4069/….',
          minLength: 1,
        ),
        'done': Schema.bool(
          description:
              'true marks the to-do as done, false as not done (again).',
        ),
      },
      required: ['id', 'done'],
    ),
    annotations: ToolAnnotations(
      title: 'Mark a to-do in the Smartschool planner done or not done',
      readOnlyHint: false,
      destructiveHint: false,
      idempotentHint: true,
      openWorldHint: true,
    ),
  ),
  handler: (request) => _mark(session, request.arguments ?? const {}),
);

Future<CallToolResult> _mark(
  SmartschoolSession session,
  Map<String, Object?> arguments,
) async {
  final id = todoArgument(arguments['id']);
  final done = switch (arguments['done']) {
    final bool done => done,
    _ => throw const ToolError(
      'done must be true (done) or false (not done). Nothing was sent.',
    ),
  };
  final state = done ? 'done' : 'not done';

  // The to-do before the mark: kept over a repeat of the session's action,
  // which reads it again (a mark sent the first time is then made already).
  PlannedElementDetail? before;
  try {
    final after = await withPlannerWrite(session, (planner) async {
      final toDo = await id.read(planner);
      before ??= toDo;
      return done ? planner.resolveToDo(toDo) : planner.unresolveToDo(toDo);
    });
    // The library sends nothing for a to-do in that state already.
    final already = before!.isResolved == done;
    return CallToolResult(
      content: [
        TextContent(
          text: [
            if (already)
              'Nothing to change: the ${formatElementSummary(before!)} is '
                  '$state already.'
            else ...[
              'Marked the ${formatElementSummary(before!)} as $state.',
              plannerListLagNote,
            ],
            '',
            formatElementDetail(after),
          ].join('\n'),
        ),
      ],
    );
  } on SmartschoolPlannerSaveUnconfirmedError catch (error) {
    return plannerWriteNotConfirmed(
      tool: 'mark_todo',
      what: before == null
          ? 'The mark of the to-do $id as $state'
          : 'The mark of the ${formatElementSummary(before!)} as $state',
      check:
          'read the to-do with read_planned_element (id $id) and look at its '
          'Done line',
      error: error,
    );
  }
}
