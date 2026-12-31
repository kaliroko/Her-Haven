/// 小情绪 · 心情手帐 —— 每天用一张小贴纸记下今天的心情
///
/// 定位：面向年轻女孩的轻量情绪打卡（替代原来的私密记录模块）。
/// 数据全部只存在本机（SharedPreferences），不联网、不上传。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/haven_models.dart';
import '../../repository/haven_store.dart';
import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/haven_widgets.dart';
import '../../widgets/spring_tap.dart';

class HavenMoodView extends StatefulWidget {
  const HavenMoodView({super.key});

  @override
  State<HavenMoodView> createState() => _HavenMoodViewState();
}

class _HavenMoodViewState extends State<HavenMoodView> {
  final TextEditingController _note = TextEditingController();

  List<MoodEntry> _entries = <MoodEntry>[];
  bool _loading = true;

  int _pick = 1; // 默认「小开心」
  int _energy = 3;

  late final String _quote;
  int _quoteSeed = DateTime.now().day + DateTime.now().month * 31;

  @override
  void initState() {
    super.initState();
    _quote = kHavenMoodQuotes[math.Random(_quoteSeed).nextInt(kHavenMoodQuotes.length)];
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await HavenStore.loadMoods();
    if (!mounted) return;
    setState(() {
      _entries = list;
      _loading = false;
    });
  }

  String get _today {
    final n = DateTime.now();
    return '${n.month} 月 ${n.day} 日';
  }

  Future<void> _save() async {
    final sticker = kHavenMoodStickers[_pick];
    final entry = MoodEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      at: DateTime.now(),
      emoji: sticker['emoji'] ?? '🌷',
      label: sticker['label'] ?? '小开心',
      note: _note.text.trim(),
      energy: _energy,
    );
    final next = <MoodEntry>[entry, ..._entries];
    setState(() => _entries = next);
    _note.clear();
    await HavenStore.saveMoods(next);
    if (!mounted) return;
    showHavenToast(context, '已保存到心情手帐');
  }

  Future<void> _remove(MoodEntry e) async {
    final next = _entries.where((x) => x.id != e.id).toList(growable: false);
    setState(() => _entries = next);
    await HavenStore.saveMoods(next);
    if (!mounted) return;
    showHavenToast(context, '已删除');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, 6, HavenSpace.page, 30 + bottom),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: <Widget>[
        FadeUpIn(
          child: HavenSectionTitle(
            title: '小情绪',
            note: '心情手帐 · 仅本机',
          ),
        ),
        FadeUpIn(
          delay: const Duration(milliseconds: 50),
          child: _buildEditor(),
        ),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
          delay: const Duration(milliseconds: 100),
          child: _buildStats(),
        ),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
          delay: const Duration(milliseconds: 150),
          child: _buildHistory(),
        ),
      ],
    );
  }

  // ── 今日心情打卡 ────────────────────────────────────────────────

  Widget _buildEditor() {
    return GlassCard(
      padding: const EdgeInsets.all(HavenSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('今天的心情', style: HavenColors.cardTitle),
              const Spacer(),
              Text(_today, style: HavenColors.small),
            ],
          ),
          const SizedBox(height: HavenSpace.sm),
          Wrap(
            spacing: HavenSpace.xs,
            runSpacing: HavenSpace.xs,
            children: <Widget>[
              for (int i = 0; i < kHavenMoodStickers.length; i++)
                _MoodSticker(
                  emoji: kHavenMoodStickers[i]['emoji'] ?? '🌷',
                  label: kHavenMoodStickers[i]['label'] ?? '',
                  selected: _pick == i,
                  onTap: () => setState(() => _pick = i),
                ),
            ],
          ),
          const SizedBox(height: HavenSpace.md),
          Row(
            children: <Widget>[
              Text('今天的小能量', style: HavenColors.small),
              const Spacer(),
              for (int i = 1; i <= 5; i++)
                SpringTap(
                  onTap: () => setState(() => _energy = i),
                  pressedScale: 0.88,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      i <= _energy
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                      color: i <= _energy
                          ? HavenColors.rose
                          : HavenColors.inkFaint,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: HavenSpace.sm),
          HavenTextField(
            controller: _note,
            hint: '想对自己说的话……（可以留空）',
            minLines: 2,
            maxLines: 4,
            maxLength: 200,
          ),
          const SizedBox(height: HavenSpace.md),
          HavenButton(
            label: '收进手帐',
            expand: true,
            height: 46,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  // ── 小统计 ──────────────────────────────────────────────────────

  Widget _buildStats() {
    final total = _entries.length;
    final days = _entries
        .map((e) => '${e.at.year}-${e.at.month}-${e.at.day}')
        .toSet()
        .length;
    String topLabel = '—';
    if (total > 0) {
      final counts = <String, int>{};
      for (final e in _entries) {
        counts[e.label] = (counts[e.label] ?? 0) + 1;
      }
      topLabel = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    }

    return GlassCard(
      padding: const EdgeInsets.all(HavenSpace.lg),
      child: Row(
        children: <Widget>[
          Expanded(child: _StatCell(label: '记录天数', value: '$days')),
          Expanded(child: _StatCell(label: '心情条数', value: '$total')),
          Expanded(child: _StatCell(label: '最常出现', value: topLabel)),
        ],
      ),
    );
  }

  // ── 历史记录 ────────────────────────────────────────────────────

  Widget _buildHistory() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: HavenPulse(),
        ),
      );
    }

    if (_entries.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('手帐还是空白的', style: HavenColors.cardTitle),
            const SizedBox(height: HavenSpace.xxs),
            Text('今天的心情，值得被好好记下来', style: HavenColors.small),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: HavenSpace.xs),
          child: Text('心情时间线', style: HavenColors.eyebrow),
        ),
        for (final e in _entries) _MoodTile(entry: e, onDelete: () => _remove(e)),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════

class _MoodSticker extends StatelessWidget {
  const _MoodSticker({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      pressedScale: 0.92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? HavenColors.roseWash : HavenColors.glassSunken,
          borderRadius: BorderRadius.circular(HavenColors.radiusPill),
          border: Border.all(
            color: selected ? HavenColors.rose : HavenColors.glassBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: HavenColors.sans,
            fontSize: 12.5,
            height: 1.2,
            color: selected ? HavenColors.rose : HavenColors.inkSoft,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: HavenColors.timer(size: 22),
        ),
        const SizedBox(height: 2),
        Text(label, style: HavenColors.small),
      ],
    );
  }
}

class _MoodTile extends StatelessWidget {
  const _MoodTile({required this.entry, required this.onDelete});

  final MoodEntry entry;
  final VoidCallback onDelete;

  String get _when {
    final t = entry.at;
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '${t.month} 月 ${t.day} 日 · $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: HavenSpace.sm),
      child: Container(
        padding: const EdgeInsets.all(HavenSpace.md),
        decoration: BoxDecoration(
          color: HavenColors.glass,
          borderRadius: BorderRadius.circular(HavenColors.radiusSm),
          border: Border.all(color: HavenColors.glassBorder),
          boxShadow: HavenColors.glassShadow(lift: 0.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: HavenColors.roseWash,
                shape: BoxShape.circle,
              ),
              child: Text(
                entry.label.isEmpty ? '·' : entry.label.substring(0, 1),
                style: TextStyle(
                  fontFamily: HavenColors.serif,
                  fontSize: 16,
                  color: HavenColors.rose,
                ),
              ),
            ),
            const SizedBox(width: HavenSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          entry.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HavenColors.cardTitle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(
                          5,
                          (i) => Icon(
                            i < entry.energy
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 11,
                            color: i < entry.energy
                                ? HavenColors.rose
                                : HavenColors.inkFaint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (entry.note.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(entry.note, style: HavenColors.body),
                  ],
                  const SizedBox(height: 4),
                  Text(_when, style: HavenColors.small),
                ],
              ),
            ),
            SpringTap(
              onTap: onDelete,
              pressedScale: 0.85,
              child: Padding(
                padding: const EdgeInsets.only(left: 6, top: 2),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: HavenColors.inkFaint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
