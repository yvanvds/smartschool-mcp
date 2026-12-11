import 'dart:async';
import 'dart:io';

import 'package:dart_mcp/stdio.dart';
import 'package:smartschool_mcp/src/client_app.dart';
import 'package:smartschool_mcp/src/downloads/download_folder.dart';
import 'package:smartschool_mcp/src/install.dart';
import 'package:smartschool_mcp/src/intradesk/intradesk_cache.dart';
import 'package:smartschool_mcp/src/log.dart';
import 'package:smartschool_mcp/src/lvs/lvs_opt_in.dart';
import 'package:smartschool_mcp/src/messages/message_cache.dart';
import 'package:smartschool_mcp/src/options.dart';
import 'package:smartschool_mcp/src/presence/presence_opt_in.dart';
import 'package:smartschool_mcp/src/server.dart';
import 'package:smartschool_mcp/src/session.dart';
import 'package:smartschool_mcp/src/settings.dart';
import 'package:smartschool_mcp/src/skore/skore_opt_in.dart';
import 'package:smartschool_mcp/src/tools/add_intradesk_weblink_tool.dart';
import 'package:smartschool_mcp/src/tools/add_lesfiche_attachments_tool.dart';
import 'package:smartschool_mcp/src/tools/add_lesson_cluster_tool.dart';
import 'package:smartschool_mcp/src/tools/add_my_group_members_tool.dart';
import 'package:smartschool_mcp/src/tools/add_to_lesson_cluster_tool.dart';
import 'package:smartschool_mcp/src/tools/archive_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/clear_lesson_tool.dart';
import 'package:smartschool_mcp/src/tools/create_intradesk_folder_tool.dart';
import 'package:smartschool_mcp/src/tools/create_lesfiche_label_tool.dart';
import 'package:smartschool_mcp/src/tools/create_lesfiche_tool.dart';
import 'package:smartschool_mcp/src/tools/create_my_group_tool.dart';
import 'package:smartschool_mcp/src/tools/create_skore_evaluation_tool.dart';
import 'package:smartschool_mcp/src/tools/create_year_plan_tool.dart';
import 'package:smartschool_mcp/src/tools/delete_my_group_tool.dart';
import 'package:smartschool_mcp/src/tools/delete_year_plan_tool.dart';
import 'package:smartschool_mcp/src/tools/duplicate_lesfiches_tool.dart';
import 'package:smartschool_mcp/src/tools/edit_lesfiche_tool.dart';
import 'package:smartschool_mcp/src/tools/edit_my_group_tool.dart';
import 'package:smartschool_mcp/src/tools/edit_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/flag_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/list_class_assignments_tool.dart';
import 'package:smartschool_mcp/src/tools/list_curricula_tool.dart';
import 'package:smartschool_mcp/src/tools/list_intradesk_folder_tool.dart';
import 'package:smartschool_mcp/src/tools/list_lesfiche_labels_tool.dart';
import 'package:smartschool_mcp/src/tools/list_lesfiches_tool.dart';
import 'package:smartschool_mcp/src/tools/list_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/list_my_groups_tool.dart';
import 'package:smartschool_mcp/src/tools/list_planned_lesson_clusters_tool.dart';
import 'package:smartschool_mcp/src/tools/list_planner_tool.dart';
import 'package:smartschool_mcp/src/tools/list_skore_evaluations_tool.dart';
import 'package:smartschool_mcp/src/tools/list_skore_gradebooks_tool.dart';
import 'package:smartschool_mcp/src/tools/list_skore_projects_tool.dart';
import 'package:smartschool_mcp/src/tools/list_trashed_lesfiches_tool.dart';
import 'package:smartschool_mcp/src/tools/list_year_plans_tool.dart';
import 'package:smartschool_mcp/src/tools/mark_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/mark_todo_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_appointment_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_assignment_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_lesfiche_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_lesson_cluster_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_lesson_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_todo_tool.dart';
import 'package:smartschool_mcp/src/tools/read_curriculum_tool.dart';
import 'package:smartschool_mcp/src/tools/read_intradesk_file_tool.dart';
import 'package:smartschool_mcp/src/tools/read_lesfiche_attachment_tool.dart';
import 'package:smartschool_mcp/src/tools/read_lesfiche_tool.dart';
import 'package:smartschool_mcp/src/tools/read_message_tool.dart';
import 'package:smartschool_mcp/src/tools/read_my_group_tool.dart';
import 'package:smartschool_mcp/src/tools/read_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/read_skore_feedback_tool.dart';
import 'package:smartschool_mcp/src/tools/read_skore_gradebook_tool.dart';
import 'package:smartschool_mcp/src/tools/read_skore_project_tool.dart';
import 'package:smartschool_mcp/src/tools/read_skore_report_tool.dart';
import 'package:smartschool_mcp/src/tools/read_year_plan_tool.dart';
import 'package:smartschool_mcp/src/tools/remove_lesfiche_attachment_tool.dart';
import 'package:smartschool_mcp/src/tools/remove_lesfiche_weblink_tool.dart';
import 'package:smartschool_mcp/src/tools/remove_my_group_members_tool.dart';
import 'package:smartschool_mcp/src/tools/reply_to_message_tool.dart';
import 'package:smartschool_mcp/src/tools/restore_lesfiches_tool.dart';
import 'package:smartschool_mcp/src/tools/save_intradesk_file_tool.dart';
import 'package:smartschool_mcp/src/tools/save_lesfiche_attachment_tool.dart';
import 'package:smartschool_mcp/src/tools/save_lesson_as_lesfiche_tool.dart';
import 'package:smartschool_mcp/src/tools/save_message_attachment_tool.dart';
import 'package:smartschool_mcp/src/tools/save_skore_feedback_tool.dart';
import 'package:smartschool_mcp/src/tools/save_skore_grades_tool.dart';
import 'package:smartschool_mcp/src/tools/save_skore_project_ratings_tool.dart';
import 'package:smartschool_mcp/src/tools/save_skore_report_comment_tool.dart';
import 'package:smartschool_mcp/src/tools/search_intradesk_tool.dart';
import 'package:smartschool_mcp/src/tools/search_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/search_planners_tool.dart';
import 'package:smartschool_mcp/src/tools/search_recipients_tool.dart';
import 'package:smartschool_mcp/src/tools/send_message_tool.dart';
import 'package:smartschool_mcp/src/tools/set_lesfiche_attachment_visibility_tool.dart';
import 'package:smartschool_mcp/src/tools/set_lesfiche_weblink_tool.dart';
import 'package:smartschool_mcp/src/tools/set_lesson_cluster_goals_tool.dart';
import 'package:smartschool_mcp/src/tools/status_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_appointment_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_assignment_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_intradesk_items_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_lesfiches_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_messages_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_planned_lesson_cluster_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_todo_tool.dart';
import 'package:smartschool_mcp/src/tools/upload_intradesk_files_tool.dart';
import 'package:smartschool_mcp/src/update_check.dart';
import 'package:smartschool_mcp/src/version.dart';

/// Serves MCP over stdin/stdout until the client closes stdin, or, started
/// with `--install` or by a double-click, installs the server for ChatGPT
/// and Codex (`lib/src/install.dart`).
///
/// When serving, stdout is the protocol channel. Diagnostics go to stderr,
/// and any stray `print` (ours or a dependency's) is redirected there as
/// well.
Future<void> main(List<String> args) async {
  final ServerOptions options;
  try {
    options = ServerOptions.parse(args);
  } on FormatException catch (error) {
    log('${error.message}\n\n${ServerOptions.usage}');
    exitCode = 64; // EX_USAGE
    return;
  }
  final interactive = stdin.hasTerminal;
  if (options.installs(interactive: interactive)) {
    exitCode = await runInstaller(
      out: stdout,
      interactive: interactive,
      clipboard: options.clipboard,
    );
    return;
  }
  await _serve(options);
}

Future<void> _serve(ServerOptions options) async {
  await runZoned(
    () async {
      final client = ClientContext();
      final source = switch (options.credentialsPath) {
        final path? => CredentialsFile(path),
        null => ExtensionSettings(client: client),
      };
      final session = SmartschoolSession(source);
      final intradeskIndex = IntradeskIndexCache.of(session);
      final downloads = DownloadFolder.resolve(source);
      final updates = UpdateChecker.fromEnvironment();
      // The tools only some accounts can use, or that read data sensitive
      // enough to need an explicit choice (the LVS), each group behind a
      // switch that is read once, now: the server offers them only when it
      // is on.
      final switches = Switches.read(source);
      final optIns = [
        skoreOptIn(session, switches[Setting.skore]),
        presenceOptIn(session, switches[Setting.presence]),
        lvsOptIn(session, switches[Setting.lvs]),
      ];
      final server = SmartschoolServer(
        stdioChannel(input: stdin, output: stdout),
        client: client,
        tools: [
          statusTool(
            session,
            updates: updates,
            downloads: () => downloads,
            client: client,
            optIns: optIns,
          ),
          listMessagesTool(session),
          readMessageTool(session),
          saveMessageAttachmentTool(session, downloads),
          searchMessagesTool(session, MessageTextCache.of(session)),
          archiveMessagesTool(session),
          markMessagesTool(session),
          flagMessagesTool(session),
          trashMessagesTool(session),
          replyToMessageTool(session),
          searchRecipientsTool(session),
          sendMessageTool(session),
          // The user's own mail groups, "Mijn groepen" (#231), their writes
          // (#232) and those of their members (#233).
          listMyGroupsTool(session),
          readMyGroupTool(session),
          createMyGroupTool(session),
          editMyGroupTool(session),
          deleteMyGroupTool(session),
          addMyGroupMembersTool(session),
          removeMyGroupMembersTool(session),
          searchIntradeskTool(session, intradeskIndex),
          listIntradeskFolderTool(session, intradeskIndex),
          readIntradeskFileTool(session, intradeskIndex),
          saveIntradeskFileTool(session, intradeskIndex, downloads),
          createIntradeskFolderTool(session, intradeskIndex),
          addIntradeskWeblinkTool(session, intradeskIndex),
          uploadIntradeskFilesTool(session, intradeskIndex),
          trashIntradeskItemsTool(session, intradeskIndex),
          searchPlannersTool(session),
          listPlannerTool(session),
          readPlannedElementTool(session),
          listClassAssignmentsTool(session),
          planLessonTool(session),
          editPlannedElementTool(session),
          clearLessonTool(session),
          planAssignmentTool(session),
          trashAssignmentTool(session),
          // Own appointments in the own planner (#237).
          planAppointmentTool(session),
          trashAppointmentTool(session),
          // Own to-do's in the own planner (#238).
          planTodoTool(session),
          markTodoTool(session),
          trashTodoTool(session),
          // A lesson cluster of a year plan planned for classes (#196).
          planLessonClusterTool(session),
          listPlannedLessonClustersTool(session),
          trashPlannedLessonClusterTool(session),
          listLesfichesTool(session),
          readLesficheTool(session),
          readLesficheAttachmentTool(session),
          saveLesficheAttachmentTool(session, downloads),
          listLesficheLabelsTool(session),
          createLesficheTool(session),
          duplicateLesfichesTool(session),
          editLesficheTool(session),
          setLesficheWeblinkTool(session),
          removeLesficheWeblinkTool(session),
          addLesficheAttachmentsTool(session),
          setLesficheAttachmentVisibilityTool(session),
          removeLesficheAttachmentTool(session),
          trashLesfichesTool(session),
          listTrashedLesfichesTool(session),
          restoreLesfichesTool(session),
          planLesficheTool(session),
          saveLessonAsLesficheTool(session),
          createLesficheLabelTool(session),
          // The year plans of the Lesfiches module and their lesson
          // clusters (#191).
          listYearPlansTool(session),
          readYearPlanTool(session),
          createYearPlanTool(session),
          addLessonClusterTool(session),
          addToLessonClusterTool(session),
          setLessonClusterGoalsTool(session),
          deleteYearPlanTool(session),
          // The learning goals of the goal selector (#186): read only.
          listCurriculaTool(session),
          readCurriculumTool(session),
          // The user's gradebooks in Skore, their own and those shared with
          // them (#167), with their reports' course comments (#171): no
          // switch, as they need no extra rights (#140, #141, #142, #143,
          // #144).
          listSkoreGradebooksTool(session),
          readSkoreGradebookTool(session),
          listSkoreEvaluationsTool(session),
          readSkoreFeedbackTool(session),
          readSkoreReportTool(session),
          createSkoreEvaluationTool(session),
          saveSkoreGradesTool(session),
          saveSkoreFeedbackTool(session),
          saveSkoreReportCommentTool(session),
          // The project gradebooks ("Projecten", #192): their projects and
          // the pupils' ratings per learning goal.
          listSkoreProjectsTool(session),
          readSkoreProjectTool(session),
          saveSkoreProjectRatingsTool(session),
          for (final optIn in optIns) ...optIn.offered,
        ],
        updates: updates,
      );
      log('version $packageVersion serving MCP on stdio');
      log('Smartschool settings: ${source.logDescription}');
      for (final optIn in optIns) {
        log(
          '${optIn.setting.formTitle}: ${optIn.state.name}'
          '${optIn.state.isOn ? ', ${optIn.tools.length} tools offered' : ''}',
        );
      }
      log(
        downloads == null
            ? 'downloads: no download folder'
            : 'downloads: saving in ${downloads.path} '
                  '(${downloads.origin.label})',
      );
      // In the background: startup never waits for GitHub, nor for deleting
      // old downloads, nor for deleting a copy an update moved aside.
      updates?.checkInBackground();
      downloads?.cleanUpInBackground();
      unawaited(
        deleteReplacedCopies(File(Platform.resolvedExecutable).parent.path),
      );
      await server.done;
      await updates?.close();
      await downloads?.idle;
      await session.close();
      log('client disconnected, shutting down');
    },
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) => stderr.writeln(line),
    ),
  );
}
