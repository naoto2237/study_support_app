// ======================================================================
// 【部品】一覧から1つえらぶ（学年・職種、学習目標、教科、絞り込み）
//
// 主な関数・クラス: showOptionPicker / OptionField
// ・showOptionPicker：下から出る画面に、えらぶ項目をボタンで並べる。えらんだら閉じて返す
// ・OptionField：入力欄と同じ見た目の欄。押すと showOptionPicker が開く
//   （Form の中で使えて、空のときは validator の文を赤で出す）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

// えらばれたもの（閉じただけなら null）
// allowClear が true のときは、いちばん上に「指定しない」を出し、えらぶと '' を返す
Future<String?> showOptionPicker(
  BuildContext context, {
  required String title,
  required List<String> options,
  String? selected,
  bool allowClear = false,
  IconData Function(String)? iconOf,
}) async {
  // えらぶ前に、入力中の欄をおわらせる（キーボードを閉じる）
  FocusManager.instance.primaryFocus?.unfocus();

  final result = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: HomeTone.bg(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      final p = sheetContext.pal;

      Widget chip(String value, String label, {IconData? icon}) {
        final isSelected = value == (selected ?? '');

        return ChoiceChip(
          label: Text(label),
          avatar: icon == null
              ? null
              : AppIcon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.white : AppColors.primary,
                ),
          selected: isSelected,
          showCheckmark: false,
          onSelected: (_) => Navigator.pop(sheetContext, value),
          labelStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : p.text,
          ),
          selectedColor: AppColors.primary,
          backgroundColor: HomeTone.fill(context),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 上のつまみ
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: HomeTone.ringOff(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 10,
                    children: [
                      if (allowClear) chip('', '指定しない'),
                      for (final option in options)
                        chip(option, option, icon: iconOf?.call(option)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  // 閉じたあと、前の入力欄に戻って入力が続かないようにする
  // （下から出る画面は、閉じると前に入力していた欄へ戻ろうとするため）
  FocusManager.instance.primaryFocus?.unfocus();
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => FocusManager.instance.primaryFocus?.unfocus(),
  );

  return result;
}

// 入力欄と同じ見た目の「えらぶ欄」
class OptionField extends FormField<String> {
  OptionField({
    super.key,
    required String title,
    required List<String> options,
    required ValueChanged<String> onChanged,
    String? value,
    String hint = 'えらんでください',
    super.validator,
    // 枠線を出すか（まわりの入力欄に枠がない画面では false。まちがいがあるときは赤い枠を出す）
    bool bordered = true,
    // 角の丸さ（まわりの入力欄に合わせる）
    double radius = appFieldRadius,
  }) : super(
         initialValue: value,
         builder: (state) {
           final context = state.context;
           final p = context.pal;
           final current = state.value ?? '';
           final hasError = state.hasError;

           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               InkWell(
                 borderRadius: BorderRadius.circular(radius),
                 onTap: () async {
                   // 入力中の欄は、showOptionPicker の中でおわらせる
                   final picked = await showOptionPicker(
                     context,
                     title: title,
                     options: options,
                     selected: current,
                   );
                   if (picked == null || picked.isEmpty) return;
                   state.didChange(picked);
                   onChanged(picked);
                 },
                 child: Container(
                   padding: const EdgeInsets.symmetric(
                     horizontal: 18,
                     vertical: 14,
                   ),
                   decoration: BoxDecoration(
                     color: HomeTone.fill(context),
                     borderRadius: BorderRadius.circular(radius),
                     border: Border.all(
                       color: hasError
                           ? AppColors.red
                           : (bordered ? p.border : Colors.transparent),
                     ),
                   ),
                   child: Row(
                     children: [
                       Expanded(
                         child: Text(
                           current.isEmpty ? hint : current,
                           style: TextStyle(
                             fontSize: current.isEmpty ? 14 : 15,
                             color: current.isEmpty ? p.muted : p.text,
                           ),
                         ),
                       ),
                       AppIcon(
                         AppIcons.caretDown,
                         color: p.secondary,
                         size: 22,
                       ),
                     ],
                   ),
                 ),
               ),
               if (hasError)
                 Padding(
                   padding: const EdgeInsets.only(left: 12, top: 6),
                   child: Text(
                     state.errorText!,
                     style: TextStyle(color: AppColors.red, fontSize: 12),
                   ),
                 ),
             ],
           );
         },
       );
}

// 一覧から、いくつかえらぶ（ルームのタグなど）
// えらびおわって「決定」を押したら、えらんだもの（一覧の順）を返す。閉じただけなら null
// max をこえてはえらべない（max が null なら、いくつでも）
Future<List<String>?> showMultiOptionPicker(
  BuildContext context, {
  required String title,
  required List<String> options,
  List<String> selected = const [],
  int? max,
  String doneLabel = '決定',
  // カテゴリごとの見出しをつけてならべるとき（{見出し: [項目, ...]}）。null なら options をそのまま
  Map<String, List<String>>? groups,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();

  // えらんでいるものと、今見ているカテゴリは、下から出る画面の外で覚えておく
  // （画面の中で覚えると、スクロールや動きで画面が作りなおされたときに、最初に戻ってしまう）
  final picked = <String>{...selected};
  String? currentGroup = groups?.keys.first;

  final result = await showModalBottomSheet<List<String>>(
    context: context,
    backgroundColor: HomeTone.bg(context),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final p = sheetContext.pal;
          final full = max != null && picked.length >= max;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: p.text,
                          ),
                        ),
                      ),
                      if (max != null)
                        Text(
                          '${picked.length}/$max',
                          style: TextStyle(fontSize: 13, color: p.secondary),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // カテゴリがあるときは、上でカテゴリをえらび、その中のタグだけを出す
                  if (groups != null) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final name in groups.keys)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _categoryChip(
                                name: name,
                                active: name == currentGroup,
                                // このカテゴリで、えらんでいる数
                                count: groups[name]!
                                    .where(picked.contains)
                                    .length,
                                onTap: () =>
                                    setSheetState(() => currentGroup = name),
                                p: p,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  // カテゴリを切りかえても、画面の高さが変わらないように、
                  // タグの部分は決まった高さにする（入りきらないときは中でスクロール）
                  SizedBox(
                    height: groups == null
                        ? null
                        // 画面の高さの約4分の1（スマホで 4〜5 行ぶん）
                        : (MediaQuery.sizeOf(sheetContext).height * 0.26).clamp(
                            160.0,
                            230.0,
                          ),
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 10,
                          children: [
                            for (final option
                                in groups == null
                                    ? options
                                    : groups[currentGroup]!)
                              _multiChip(
                                option: option,
                                on: picked.contains(option),
                                // いっぱいのときは、えらんでいないものは押せない
                                onChanged: (!picked.contains(option) && full)
                                    ? null
                                    : (on) => setSheetState(() {
                                        on
                                            ? picked.add(option)
                                            : picked.remove(option);
                                      }),
                                p: p,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TextButton(
                        onPressed: picked.isEmpty
                            ? null
                            : () => setSheetState(picked.clear),
                        child: const Text('すべて外す'),
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(
                          sheetContext,
                          // 一覧の順にならべて返す
                          [
                            for (final o in options)
                              if (picked.contains(o)) o,
                          ],
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          doneLabel,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  FocusManager.instance.primaryFocus?.unfocus();
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => FocusManager.instance.primaryFocus?.unfocus(),
  );

  return result;
}

// いくつもえらぶ画面の、タグ1つ分のボタン
Widget _multiChip({
  required String option,
  required bool on,
  required ValueChanged<bool>? onChanged,
  required AppPalette p,
}) {
  return FilterChip(
    label: Text('#$option'),
    selected: on,
    showCheckmark: false,
    onSelected: onChanged,
    labelStyle: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: on ? Colors.white : p.text,
    ),
    selectedColor: AppColors.primary,
    backgroundColor: HomeTone.fillNow,
    disabledColor: HomeTone.fillNow,
    side: BorderSide.none,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
  );
}

// いくつもえらぶ画面の、上のカテゴリのボタン（えらんでいる数も出す）
Widget _categoryChip({
  required String name,
  required bool active,
  required int count,
  required VoidCallback onTap,
  required AppPalette p,
}) {
  return Material(
    // えらんだもの：濃い面に白い字／えらんでいないもの：灰色の面
    color: active ? p.text : HomeTone.fillNow,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    child: InkWell(
      customBorder: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: active ? HomeTone.bgNow : p.secondary,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
