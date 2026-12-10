// ======================================================================
// 【部品】やること・試験を決める小さな画面
//
// 主な関数: showPlanItemEditor / showTestEditor
// 使う画面: plan_screen.dart・all_plans_screen.dart
// ・まちがいは、画面の中に赤い文字で知らせる
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/plan/plan_widgets.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';
import 'package:study_support_app/theme/error_dialog.dart';

// 日にちをえらぶ（今日から1年先まで）
Future<String?> pickPlanDay(BuildContext context, String current) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  var initial = StudyPlan.parseDay(current) ?? today;
  if (initial.isBefore(today)) initial = today;

  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: today,
    lastDate: today.add(const Duration(days: 365)),
    locale: const Locale('ja'),
  );
  return picked == null ? null : StudyPlan.dayKey(picked);
}

// 日にちのボタン（押すと、日にちをえらぶ）
class _DayButton extends StatelessWidget {
  final String day;
  final VoidCallback onTap;

  const _DayButton({required this.day, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      color: p.field,
      borderRadius: BorderRadius.circular(appFieldRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(appFieldRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              AppIcon(
                AppIcons.calendarBlank,
                size: 20,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  StudyPlan.longLabel(day),
                  style: TextStyle(fontSize: 15, color: p.text),
                ),
              ),
              AppIcon(AppIcons.caretDown, size: 18, color: p.secondary),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// やることを足す・直す（item をわたすと直す。消すボタンも出る）
// ---------------------------------------------------------------------
Future<void> showPlanItemEditor(
  BuildContext context, {
  PlanItem? item,
  String? day,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.pal.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _PlanItemEditor(item: item, day: day ?? StudyPlan.todayKey),
  );
}

class _PlanItemEditor extends StatefulWidget {
  final PlanItem? item;
  final String day;

  const _PlanItemEditor({this.item, required this.day});

  @override
  State<_PlanItemEditor> createState() => _PlanItemEditorState();
}

class _PlanItemEditorState extends State<_PlanItemEditor> {
  late String _subject = widget.item?.subject ?? ProfileOptions.subjects.first;
  late String _day = widget.item?.date ?? widget.day;
  late int _minutes = widget.item?.minutes ?? 30;
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  String? _error;
  bool _saving = false;

  static const _choices = [15, 30, 45, 60, 90, 120];

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'やることを書いてください');
      return;
    }
    if (title.length > StudyPlan.maxTitle) {
      setState(() => _error = 'やることは${StudyPlan.maxTitle}文字までにしてください');
      return;
    }

    setState(() => _saving = true);
    final next = PlanItem(
      id: widget.item?.id ?? '',
      date: _day,
      subject: _subject,
      title: title,
      minutes: _minutes,
      done: widget.item?.done ?? false,
    );
    try {
      if (widget.item == null) {
        await StudyPlan.add(next);
      } else {
        await StudyPlan.update(next);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('やることを保存できませんでした: $e');
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存できませんでした。もう一度お試しください';
        });
      }
    }
  }

  Future<void> _delete() async {
    final item = widget.item;
    if (item == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'やることを消す',
      message: '「${item.title}」を消しますか？',
      okText: '消す',
      okColor: AppColors.red,
    );
    if (ok != true || !mounted) return;
    try {
      await StudyPlan.delete(item);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('やることを消せませんでした: $e');
      if (mounted) await showErrorDialog(context, '消せませんでした。もう一度お試しください。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    Widget chip(
      String label,
      bool selected,
      VoidCallback onTap, {
      IconData? icon,
    }) => ChoiceChip(
      label: Text(label),
      avatar: icon == null
          ? null
          : AppIcon(
              icon,
              size: 17,
              color: selected ? Colors.white : planSubjectColor(label),
            ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : p.text,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: p.field,
      side: BorderSide.none,
      shape: const StadiumBorder(),
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.item == null ? 'やることを足す' : 'やることを直す',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('教科'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in ProfileOptions.subjects)
                    chip(
                      s,
                      s == _subject,
                      () => setState(() => _subject = s),
                      icon: ProfileOptions.subjectIcon(s),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('やること'),
              TextField(
                controller: _title,
                maxLength: StudyPlan.maxTitle,
                style: TextStyle(fontSize: 15, color: p.text),
                decoration: appFieldDecoration(
                  context,
                  '例：問題集 p.24〜30',
                ).copyWith(counterText: ''),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('時間'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in _choices)
                    chip(
                      StudyPlan.minutesLabel(m),
                      m == _minutes,
                      () => setState(() => _minutes = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('日にち'),
              _DayButton(
                day: _day,
                onTap: () async {
                  final picked = await pickPlanDay(context, _day);
                  if (picked != null) setState(() => _day = picked);
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 13, color: AppColors.red),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryStrong,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    '保存する',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (widget.item != null)
                Center(
                  child: TextButton(
                    onPressed: _saving ? null : _delete,
                    child: Text(
                      'このやることを消す',
                      style: TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// 次の試験を決める・変える（current をわたすと、消すボタンも出る）
// ---------------------------------------------------------------------
Future<void> showTestEditor(BuildContext context, {PlanTest? current}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.pal.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _TestEditor(current: current),
  );
}

class _TestEditor extends StatefulWidget {
  final PlanTest? current;

  const _TestEditor({this.current});

  @override
  State<_TestEditor> createState() => _TestEditorState();
}

class _TestEditorState extends State<_TestEditor> {
  late final _name = TextEditingController(text: widget.current?.name ?? '');
  String? _day;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = widget.current?.date;
    if (current != null && StudyPlan.daysUntil(current) >= 0) _day = current;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final day = _day;
    if (day == null) {
      setState(() => _error = '試験の日をえらんでください');
      return;
    }
    setState(() => _saving = true);
    try {
      // 同じ試験の日を直すときは、始めた日をそのままにする（何％できたかが変わらない）
      final keepStart = widget.current != null && widget.current!.date == day;
      await StudyPlan.setTest(
        name.isEmpty ? '試験' : name,
        day,
        startDate: keepStart ? widget.current!.startDate : null,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('試験の日を保存できませんでした: $e');
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存できませんでした。もう一度お試しください';
        });
      }
    }
  }

  Future<void> _clear() async {
    final ok = await showConfirmDialog(
      context,
      title: '試験を外す',
      message: '試験の日を外しますか？\nやることは消えません。',
      okText: '外す',
      okColor: AppColors.red,
    );
    if (ok != true || !mounted) return;
    try {
      await StudyPlan.clearTest();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('試験を外せませんでした: $e');
      if (mounted) await showErrorDialog(context, '外せませんでした。もう一度お試しください。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.current == null ? '試験の日を決める' : '試験を変える',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('試験の名前'),
              TextField(
                controller: _name,
                maxLength: 30,
                style: TextStyle(fontSize: 15, color: p.text),
                decoration: appFieldDecoration(
                  context,
                  '例：期末テスト、英検、入試',
                ).copyWith(counterText: ''),
              ),
              const SizedBox(height: 16),
              const AppFieldLabel('試験の日'),
              _DayButton(
                day: _day ?? '',
                onTap: () async {
                  final picked = await pickPlanDay(context, _day ?? '');
                  if (picked != null) {
                    setState(() {
                      _day = picked;
                      _error = null;
                    });
                  }
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 13, color: AppColors.red),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryStrong,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    '保存する',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (widget.current != null)
                Center(
                  child: TextButton(
                    onPressed: _saving ? null : _clear,
                    child: Text(
                      '試験を外す',
                      style: TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
