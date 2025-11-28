// lib/widgets/tasks_list_dialog.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/task.dart';
import '../utils/time_utils.dart';

class TasksListDialog extends StatelessWidget {
  const TasksListDialog({Key? key}) : super(key: key);

  /// compute worked seconds for a task (summing workPeriods, excluding idles)
  int _workedSecondsForTask(TaskModel task) {
    int total = 0;
    for (var wp in task.workPeriods) {
      if (wp.endTime != null) {
        total += wp.endTime!.difference(wp.startTime).inSeconds;
      } else {
        total += DateTime.now().difference(wp.startTime).inSeconds;
      }
    }

    // subtract idle seconds that occur within this task
    for (var ip in task.idlePeriods) {
      if (ip.endTime != null) {
        total -= ip.endTime!.difference(ip.startTime).inSeconds;
      } else {
        total -= DateTime.now().difference(ip.startTime).inSeconds;
      }
    }
    if (total < 0) total = 0;
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<AppState>(context);
    final tasks = state.allTasks;

    return Dialog(
      insetPadding: EdgeInsets.all(12),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: EdgeInsets.all(12),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                Icon(Icons.list, color: Colors.purple),
                SizedBox(width: 8),
                Expanded(child: Text('All Tasks (${tasks.length})', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close),
                )
              ],
            ),
            SizedBox(height: 8),

            Expanded(
              child: tasks.isEmpty
                  ? Center(child: Text('No tasks yet.'))
                  : ListView.separated(
                      itemCount: tasks.length,
                      separatorBuilder: (_, __) => SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final task = tasks[idx];
                        final workedSec = _workedSecondsForTask(task);
                        return TaskCard(
                          task: task,
                          workedSeconds: workedSec,
                          onDelete: () {
                            // show confirm before deleting
                            showDialog(
                              context: context,
                              builder: (_) {
                                return AlertDialog(
                                  title: Text('Delete Task'),
                                  content: Text('Delete "${task.description ?? "Task"}"? This cannot be undone.'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(context); // close confirm
                                        state.deleteTask(task.id);
                                      },
                                      child: Text('Delete'),
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                          onSwitch: () {
                            if (task.status != 'completed') {
                              state.switchToTask(task);
                              Navigator.pop(context);
                            } else {
                              // can't switch to completed task; optionally offer to view details
                              state.currentTask = task;
                              state.currentScreen = 'details';
                              state.notifyListeners();
                              Navigator.pop(context);
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class TaskCard extends StatefulWidget {
  final TaskModel task;
  final int workedSeconds;
  final VoidCallback onDelete;
  final VoidCallback onSwitch;

  const TaskCard({
    Key? key,
    required this.task,
    required this.workedSeconds,
    required this.onDelete,
    required this.onSwitch,
  }) : super(key: key);

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool expanded = false;

  Widget _smallChip(String text, {Color? color}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      margin: EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: color ?? Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: Colors.grey[800])),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: title, status, actions
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.work_outline, color: Colors.blue),
                SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onSwitch,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(child: Text(t.description ?? 'Task', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                          if (t.status == 'completed')
                            Container(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)), child: Text('Completed', style: TextStyle(color: Colors.blue[700], fontWeight: FontWeight.bold)))
                          else
                            Container(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(8)), child: Text('Active', style: TextStyle(color: Colors.green[700], fontWeight: FontWeight.bold)))
                        ]),
                        SizedBox(height: 6),
                        Row(children: [
                          if (t.category != null) _smallChip(t.category!),
                          if (t.tags != null) ...t.tags!.map((tg) => _smallChip('#$tg')).toList(),
                        ]),
                        SizedBox(height: 6),
                        Text('Started: ${formatDateTimeShort(t.startTime)}', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ),
                Column(
                  children: [
                    IconButton(icon: Icon(Icons.delete, color: Colors.red), onPressed: widget.onDelete),
                    IconButton(icon: Icon(expanded ? Icons.expand_less : Icons.expand_more), onPressed: () => setState(() => expanded = !expanded)),
                  ],
                )
              ],
            ),

            Divider(),

            // Stats row
            Row(
              children: [
                Icon(Icons.access_time, size: 18, color: Colors.grey[700]),
                SizedBox(width: 6),
                Text(formatTime(widget.workedSeconds), style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(width: 12),
                Icon(Icons.play_circle_fill, size: 18, color: Colors.green),
                SizedBox(width: 6),
                Text('${t.workPeriods.length} periods'),
                SizedBox(width: 12),
                Icon(Icons.pause_circle_filled, size: 18, color: Colors.orange),
                SizedBox(width: 6),
                Text('${t.idlePeriods.length} idle'),
                SizedBox(width: 12),
                Icon(Icons.timer, size: 18, color: Colors.blue),
                SizedBox(width: 6),
                Text('${t.hourlyLogs.length} hourly logs'),
              ],
            ),

            // Expanded details: hourly logs and idle descriptions
            if (expanded) ...[
              SizedBox(height: 12),
              // Hourly logs
              Text('Hourly Prompts', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              if (t.hourlyLogs.isEmpty)
                Text('No hourly prompts logged.', style: TextStyle(color: Colors.grey[600]))
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: t.hourlyLogs.map((hl) {
                    return Container(
                      margin: EdgeInsets.only(bottom: 8),
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(
                          children: [
                            Text('${formatDateTimeShort(hl.startTime)} → ${formatDateTimeShort(hl.endTime)}', style: TextStyle(fontSize: 12, color: Colors.blue[800])),
                            SizedBox(width: 8),
                            Text('(${formatTime(hl.endTime.difference(hl.startTime).inSeconds)})', style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                          ],
                        ),
                        SizedBox(height: 6),
                        Text(hl.description, style: TextStyle(fontSize: 14)),
                        if (hl.workPeriodId != null) SizedBox(height: 6),
                        if (hl.workPeriodId != null) Text('Related period: ${hl.workPeriodId}', style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                      ]),
                    );
                  }).toList(),
                ),

              SizedBox(height: 12),

              // Idle periods
              Text('Idle Periods', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              if (t.idlePeriods.isEmpty)
                Text('No idle periods.', style: TextStyle(color: Colors.grey[600]))
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: t.idlePeriods.map((ip) {
                    final durationSec = (ip.endTime ?? DateTime.now()).difference(ip.startTime).inSeconds;
                    return Container(
                      margin: EdgeInsets.only(bottom: 8),
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(8)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text('${formatDateTimeShort(ip.startTime)}', style: TextStyle(fontSize: 12, color: Colors.orange[800])),
                          SizedBox(width: 8),
                          Text(ip.endTime != null ? '→ ${formatDateTimeShort(ip.endTime!)}' : '→ Ongoing', style: TextStyle(fontSize: 12, color: Colors.orange[800])),
                          SizedBox(width: 8),
                          Text('(${formatTime(durationSec)})', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
                        ]),
                        // If you previously recorded a description for idle (e.g., via recoverFromIdle),
                        // you might have stored it on the previous workPeriod.description. Show it when present:
                        SizedBox(height: 6),
                        if (t.workPeriods.isNotEmpty)
                          // find the workPeriod immediately before this idle (heuristic)
                          Builder(builder: (ctx) {
                            final prev = t.workPeriods.where((w) => w.endTime != null && w.endTime!.isAtSameMomentAs(ip.startTime)).toList();
                            // fallback: take last workPeriod whose endTime is <= idle start
                            WorkPeriod? candidate;
                            if (prev.isNotEmpty) candidate = prev.first;
                            if (candidate == null) {
                              final earlier = t.workPeriods.where((w) => w.endTime != null && w.endTime!.isBefore(ip.startTime)).toList();
                              if (earlier.isNotEmpty) candidate = earlier.last;
                            }
                            if (candidate != null && candidate.description != null && candidate.description!.isNotEmpty) {
                              return Text('Before break: ${candidate.description}', style: TextStyle(color: Colors.grey[800]));
                            }
                            return SizedBox.shrink();
                          }),
                      ]),
                    );
                  }).toList(),
                ),
            ],
          ],
        ),
      ),
    );
  }
}




















// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';
// import '../main.dart';
// import '../utils/time_utils.dart';

// class TasksListDialog extends StatelessWidget {
//   @override
//   Widget build(BuildContext context) {
//     final state = Provider.of<AppState>(context);
//     return Dialog(
//       child: Container(
//         width: 800,
//         padding: EdgeInsets.all(12),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Row(children: [Icon(Icons.list, color: Colors.purple), SizedBox(width: 8), Text('All Tasks', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))]), IconButton(icon: Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
//             SizedBox(height: 8),
//             Expanded(
//               child: ListView.separated(
//                 shrinkWrap: true,
//                 itemCount: state.allTasks.length,
//                 separatorBuilder: (_, __) => SizedBox(height: 8),
//                 itemBuilder: (_, idx) {
//                   final t = state.allTasks[idx];
//                   final isCurrent = state.currentTask != null && state.currentTask!.id == t.id;
//                   final workedSeconds = t.workPeriods.fold<int>(0, (prev, p) {
//                     if (p.endTime != null) return prev + p.endTime!.difference(p.startTime).inSeconds;
//                     return prev + DateTime.now().difference(p.startTime).inSeconds;
//                   });
//                   return Container(
//                     padding: EdgeInsets.all(12),
//                     decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: isCurrent ? Colors.blue[50] : Colors.white, border: Border.all(color: isCurrent ? Colors.blue : Colors.grey[200]!)),
//                     child: Row(
//                       children: [
//                         Expanded(
//                           child: InkWell(
//                             onTap: () {
//                               if (!isCurrent && t.status != 'completed') {
//                                 Provider.of<AppState>(context, listen: false).switchToTask(t);
//                                 Navigator.pop(context);
//                               }
//                             },
//                             child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
//                               Row(children: [
//                                 Text(t.description.isNotEmpty ? t.description : 'Task ${idx + 1}', style: TextStyle(fontWeight: FontWeight.bold)),
//                                 if (isCurrent) Padding(padding: EdgeInsets.only(left: 8), child: Chip(label: Text('Current', style: TextStyle(color: Colors.white)), backgroundColor: Colors.blue)),
//                                 if (t.category.isNotEmpty) Padding(padding: EdgeInsets.only(left: 8), child: Chip(label: Text(t.category), backgroundColor: Colors.purple[50]))
//                               ]),
//                               if (t.tags.isNotEmpty) Wrap(spacing: 6, children: t.tags.map((tg) => Chip(label: Text('#$tg'))).toList()),
//                               SizedBox(height: 6),
//                               Text('Started: ${formatDateTimeLong(t.startTime)}', style: TextStyle(color: Colors.grey[600])),
//                             ]),
//                           ),
//                         ),
//                         Column(
//                           crossAxisAlignment: CrossAxisAlignment.end,
//                           children: [
//                             Chip(label: Text(t.status), backgroundColor: t.status == 'completed' ? Colors.blue[50] : t.status == 'idle' ? Colors.orange[50] : Colors.green[50]),
//                             SizedBox(height: 6),
//                             Text(formatTime(workedSeconds)),
//                             SizedBox(height: 6),
//                             Row(children: [
//                               IconButton(icon: Icon(Icons.delete, color: Colors.red), onPressed: () {
//                                 showDialog(context: context, builder: (_) {
//                                   return AlertDialog(
//                                     title: Text('Delete Task'),
//                                     content: Text('Are you sure you want to delete this task? This action cannot be undone.'),
//                                     actions: [
//                                       TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
//                                       ElevatedButton(onPressed: () {
//                                         Provider.of<AppState>(context, listen: false).deleteTask(t.id);
//                                         Navigator.pop(context);
//                                         Navigator.pop(context);
//                                       }, child: Text('Delete'))
//                                     ],
//                                   );
//                                 });
//                               }),
//                             ])
//                           ],
//                         )
//                       ],
//                     ),
//                   );
//                 },
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
