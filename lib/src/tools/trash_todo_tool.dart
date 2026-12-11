import 'package:dart_mcp/server.dart';

import '../planner/planner_writes.dart';
import '../planner/todos.dart';
import '../session.dart';
import 'server_tool.dart';

/// `trash_todo`: moves a to-do of the user's own planner (#238), done or
/// not, to the planner's trash, where it can be restored in Smartschool for
/// 30 days (`PlannerService.trashToDo`, dartschool#267).
///
/// The to-do is gone from the user's planner, so the tool is marked
/// destructive (for Claude Desktop to ask for approval before every call),
/// as `trash_appointment` is. The library refuses a colleague's to-do and
/// one the planner does not let the user trash before sending anything; it
/// sends the trash once, and confirms it by reading the to-do again
/// ([trashOwnElement]).
ServerTool trashTodoTool(SmartschoolSession session) => ServerTool(
  definition: Tool(
    name: 'trash_todo',
    title: 'Move a to-do to the Smartschool planner\'s trash',
    description:
        'Moves a to-do of the user\'s own Smartschool planner, done or not, '
        'to the planner\'s trash, by the id list_planner or plan_todo gives. '
        'The planner no longer shows it. It can be restored from the '
        'planner\'s trash in Smartschool for 30 days; this tool cannot '
        'restore it. Only the user\'s own to-do\'s can be moved to the trash; '
        'to tick one off instead, use mark_todo. Before calling this tool, '
        'read the to-do with read_planned_element, show the user its day and '
        'time and its name, say that it can be restored from the planner\'s '
        'trash in Smartschool, and only call this tool after the user has '
        'explicitly confirmed it. If the result says the to-do may or may '
        'not have been moved to the trash, do not call this tool again for '
        'it: check it with read_planned_element and tell the user.',
    inputSchema: Schema.object(
      properties: {
        'id': Schema.string(
          description:
              'The id of a to-do of your own planner, as list_planner shows '
              'it, like planned-to-dos/4069/….',
          minLength: 1,
        ),
      },
      required: ['id'],
    ),
    annotations: ToolAnnotations(
      title: 'Move a to-do to the Smartschool planner\'s trash',
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: false,
      openWorldHint: true,
    ),
  ),
  handler: (request) {
    final id = todoArgument((request.arguments ?? const {})['id'], trash: true);
    return trashOwnElement(
      session,
      tool: 'trash_todo',
      id: id,
      kind: 'to-do',
      trash: (planner, toDo) => planner.trashToDo(toDo),
      gone: 'it is gone from the to-do column of your planner',
    );
  },
);
