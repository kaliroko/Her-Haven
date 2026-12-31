/// 主壳 —— 「云朵奶油 · 甜玻璃」风格（不再照搬原型网页的顶部文字标签）
///
/// 结构：
///   顶部只留品牌字「Her Haven / SAPPHIC · 专属空间」，滚动时自动折起；
///   底部是一条悬浮的圆角玻璃 dock —— 图标 + 短标签，选中时糖果色药丸
///   用弹簧滑过去，单手拇指就能切换 6 个模块。
///
/// 视图切换仍是 MD3 fade-through：
///   旧页 30% 时长淡出 → 新页在剩下 70% 里淡入并上移 8px，
///   暗色下更稳、更贵；已访问过的页面才保留在树里，视频不会偷拉流。
///
/// 滚动联动：往下滚 72px 之内品牌字慢慢折起（高度 + 透明度一起收），
/// 状态走 ValueNotifier，只重绘头部，不连累整页。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/haven.dart';
import '../../widgets/haven_widgets.dart';
import '../../widgets/spring_tap.dart';
import 'haven_cat.dart';
import 'haven_diary.dart';
import 'haven_home.dart';
import 'haven_mood.dart';
import 'haven_sync.dart';

/// 标签顺序 —— 首页 / 私语 / 小情绪 / 猫猫 / 同城
/// （影音已换成「养像素猫」，呼吸放松也已移除）
const List<String> kHavenTabs = <String>[
  '首页',
  '私语',
  '小情绪',
  '猫猫',
  '匹配',
];

/// 底部悬浮dock 的图标（顺序与 kHavenTabs 对应）
const List<IconData> kHavenTabIcons = <IconData>[
  Icons.favorite_rounded,
  Icons.edit_rounded,
  Icons.sentiment_satisfied_alt_rounded,
  Icons.pets_rounded,
  Icons.people_alt_rounded,
];

/// 同频页换一张自己的背景（kali.jpg）
const int _kSyncTab = 4;

class HavenShell extends StatefulWidget {
  const HavenShell({super.key});

  @override
  State<HavenShell> createState() => _HavenShellState();
}

class _HavenShellState extends State<HavenShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tab =
      TabController(length: kHavenTabs.length, vsync: this);

  int _index = 0;

  /// 是否已经进过同频 —— 第一次进入才去解码 kali.jpg
  bool _syncVisited = false;

  /// 0 = 顶部展开，1 = 品牌完全折起
  final ValueNotifier<double> _collapse = ValueNotifier<double>(0);

  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _tab.addListener(_onTabChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
  }

  @override
  void dispose() {
    _tab.removeListener(_onTabChanged);
    _tab.dispose();
    _collapse.dispose();
    _restoreSystemUi();
    super.dispose();
  }

  void _onTabChanged() {
    if (_index == _tab.index) return;
    final next = _tab.index;

    if (next == _kSyncTab) _syncVisited = true;

    setState(() => _index = next);
    _collapse.value = 0;

    _restoreSystemUi();
  }

  void _restoreSystemUi() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ));
  }

  void _goTo(int i) {
    if (i < 0 || i >= kHavenTabs.length) return;
    _tab.animateTo(
      i,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// 只处理竖向滚动；横向（标签栏自己的滚动）忽略。
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;

    // 量化到 1/24 档：折叠视觉上仍然连续，但头部不会每帧都重建
    final raw = (n.metrics.pixels / 72).clamp(0.0, 1.0);
    final t = (raw * 24).roundToDouble() / 24;
    if ((_collapse.value - t).abs() > 0.001) _collapse.value = t;

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final isSync = _index == _kSyncTab;
    // 猫猫页：房间要铺满全屏（除底部 dock），顶部品牌头折成 0 高
    final isCat = _index == 3;

    return PopScope<Object?>(
      // 猫猫页占满屏幕（dock 隐藏）：系统返回键 = 回首页
      canPop: !isCat,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && isCat) _goTo(0);
      },
      child: HavenBackground(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _buildSyncBackdrop(isSync, _syncVisited),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920.0),
                child: Column(
                  children: <Widget>[
                    ClipRect(
                      child: Align(
                        alignment: Alignment.topCenter,
                        heightFactor: isCat ? 0.0 : 1.0,
                        child: ValueListenableBuilder<double>(
                          valueListenable: _collapse,
                          builder: (context, t, _) => _buildHeader(top, t),
                        ),
                      ),
                    ),
                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: _FadeThroughBody(
                          index: _index,
                          children: <Widget>[
                            HavenHomeView(onGo: _goTo),
                            const HavenDiaryView(),
                            const HavenMoodView(),
                            HavenCatView(onClose: () => _goTo(0)),
                            const HavenSyncView(),
                          ],
                        ),
                      ),
                    ),
                    if (!isCat) _buildDock(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  /// 同频页专属背景：一块柔和的奶紫 + 玫瑰光晕（不再用任何图片）
  ///
  /// 只有在切到「同频」时才淡入，离开时淡出。
  Widget _buildSyncBackdrop(bool active, bool visited) {
    if (!visited) return const SizedBox.shrink();

    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: active ? 1 : 0),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(opacity: value, child: child);
        },
        child: ColoredBox(
          color: HavenColors.bgSoft.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  Widget _buildHeader(double top, double t) {
    final dim = t.clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        // 折起来之后给头部垫一层底色，滚动时文字不会和背景图糊在一起
        color: HavenColors.bg.withValues(alpha: 0.82 * dim),
      ),
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, top + 10, HavenSpace.page, HavenSpace.xs),
      child: ClipRect(
        child: Align(
          alignment: Alignment.topLeft,
          heightFactor: (1 - dim).clamp(0.0, 1.0),
          child: Opacity(
            opacity: (1 - dim).clamp(0.0, 1.0),
            child: _buildBrand(),
          ),
        ),
      ),
    );
  }

  Widget _buildBrand() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Her Haven',
                style: HavenColors.brand,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: HavenSpace.xxs),
              Text('SAPPHIC · 专属空间', style: HavenColors.brandSub),
            ],
          ),
        ),
      ],
    );
  }

  /// 底部悬浮 dock —— 6 个圆角胶囊，选中态带一枚糖果色药丸与图标
  ///
  /// 这一版**完全不走原型网页的顶部文字标签**：
  /// 底部拇指区悬浮一条玻璃 dock，图标 + 短标签，选中时药丸从上一项
  /// 用弹簧滑过来，图标轻微放大，手感更"软"，更适合女性用户单手操作。
  Widget _buildDock() {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(14, 0, 14, bottom > 0 ? bottom : 10),
      child: AnimatedBuilder(
        animation: _tab,
        builder: (context, _) {
          final current = _tab.index;
          final t = _tab.animation?.value ?? current.toDouble();
          return Container(
            height: 66,
            decoration: BoxDecoration(
              color: HavenColors.glassOpaque,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: HavenColors.glassBorder),
              boxShadow: HavenColors.glassShadow(lift: 0.6),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final itemW = box.maxWidth / kHavenTabs.length;
                // 药丸位置用连续值插值：手指滑到哪，糖果块就跟到哪
                final pillLeft = itemW * t + (itemW - 52) / 2;
                return Stack(
                  children: <Widget>[
                    Positioned(
                      left: pillLeft.clamp(0.0, box.maxWidth - 52),
                      top: 8,
                      child: IgnorePointer(
                        child: Container(
                          width: 52,
                          height: 26,
                          decoration: BoxDecoration(
                            color: HavenColors.roseWash,
                            borderRadius:
                                BorderRadius.circular(HavenColors.radiusPill),
                            border: Border.all(
                              color: HavenColors.roseEdge
                                  .withValues(alpha: 0.30),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        for (int i = 0; i < kHavenTabs.length; i++)
                          Expanded(child: _dockItem(i, current == i)),
                      ],
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _dockItem(int i, bool active) {
    final label = kHavenTabs[i];
    final icon = kHavenTabIcons[i];
    final color = active ? HavenColors.rose : HavenColors.inkFaint;
    return SpringTap(
      onTap: () => _goTo(i),
      pressedScale: 0.92,
      haptic: active,
      // 整格都要能点：deferToChild 会让图标/文字之外的空白失效
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: double.infinity,
        height: 66,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedScale(
              scale: active ? 1.08 : 1.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(height: 9),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: HavenColors.sans,
                fontSize: 10.5,
                height: 1.1,
                letterSpacing: 0.2,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════
// MD3 fade-through 视图容器
// ══════════════════════════════════════════════════════════════════════

/// 六个模块同时活在一个 Stack 里，但只画当前页。
///
/// ★ 为什么不用 TabBarView：
///   它只会横向滑，而且会和「整页淡入」叠在一起，暗色下容易闪。
///   fade-through 是 Material 对「同一层级的内容切换」给出的标准转场。
/// ★ 为什么不是 IndexedStack：
///   IndexedStack 没有转场，而且一上来就把六页全建出来（视频会立刻开始拉流）。
///   这里用 visited 集合，只有去过的页才建。
class _FadeThroughBody extends StatefulWidget {
  const _FadeThroughBody({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_FadeThroughBody> createState() => _FadeThroughBodyState();
}

class _FadeThroughBodyState extends State<_FadeThroughBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );

  final Set<int> _visited = <int>{};
  int _current = 0;
  int _previous = 0;

  @override
  void initState() {
    super.initState();
    _current = widget.index;
    _visited.add(_current);
  }

  @override
  void didUpdateWidget(covariant _FadeThroughBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _previous = _current;
      _current = widget.index;
      _visited.add(_current);
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            for (int i = 0; i < widget.children.length; i++) _page(i, t),
          ],
        );
      },
    );
  }

  Widget _page(int i, double t) {
    if (!_visited.contains(i)) return const SizedBox.shrink();

    final incoming = i == _current;
    final outgoing = i == _previous && i != _current;

    // MD3 fade-through：旧页在前 30% 退场，新页在剩下的 70% 进场
    final outT = (t / 0.3).clamp(0.0, 1.0);
    final inT = ((t - 0.3) / 0.7).clamp(0.0, 1.0);

    final opacity = incoming
        ? Curves.easeOutCubic.transform(inT)
        : (outgoing ? 1 - Curves.easeInCubic.transform(outT) : 0.0);
    final dy = incoming ? (1 - inT) * 12 : 0.0;

    return IgnorePointer(
      ignoring: !incoming,
      child: ExcludeSemantics(
        excluding: !incoming,
        child: Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: TickerMode(
              enabled: incoming,
              child: widget.children[i],
            ),
          ),
        ),
      ),
    );
  }
}
