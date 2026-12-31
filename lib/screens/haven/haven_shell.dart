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
import '../swipe_video_screen.dart';
import 'haven_diary.dart';
import 'haven_home.dart';
import 'haven_learn.dart';
import 'haven_moment.dart';
import 'haven_sync.dart';

/// 标签顺序 —— 6 个模块 + 原有的「影音」视频流
/// （呼吸放松已按需求移除，腾出一个标签位，导航更轻松）
const List<String> kHavenTabs = <String>[
  '首页',
  '私语',
  '自慰时刻',
  '影音',
  '同频',
  '瑟瑟科普',
];

/// 底部悬浮dock 的图标（顺序与 kHavenTabs 对应）
const List<IconData> kHavenTabIcons = <IconData>[
  Icons.favorite_rounded,
  Icons.edit_rounded,
  Icons.self_improvement_rounded,
  Icons.play_circle_fill_rounded,
  Icons.people_alt_rounded,
  Icons.menu_book_rounded,
];

/// 视频页不参与「滚动折头」——它本身是整页手势区，折叠会打架
const int _kVideoTab = 3;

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

  /// 进全屏视频之前停在哪一页 —— 退出全屏时回到这里
  int _indexBeforeVideo = 0;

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
    // 背景图提前解码，首帧不会先黑一下再出现
    // （资源在包里，失败只会记一条日志，不影响启动）
    precacheImage(
      const AssetImage('assets/images/haven_bg.png'),
      context,
    );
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

    if (next == _kVideoTab && _index != _kVideoTab) {
      _indexBeforeVideo = _index;
    }
    if (next == _kSyncTab) _syncVisited = true;

    setState(() => _index = next);
    _collapse.value = 0;

    // 视频页进沉浸式全屏；其余页面回到边到边
    if (next == _kVideoTab) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _restoreSystemUi();
    }
  }

  void _restoreSystemUi() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
    ));
  }

  void _exitVideo() {
    _goTo(_indexBeforeVideo);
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
    if (_index == _kVideoTab) return false;

    // 量化到 1/24 档：折叠视觉上仍然连续，但头部不会每帧都重建
    final raw = (n.metrics.pixels / 72).clamp(0.0, 1.0);
    final t = (raw * 24).roundToDouble() / 24;
    if ((_collapse.value - t).abs() > 0.001) _collapse.value = t;

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final isVideo = _index == _kVideoTab;
    final isSync = _index == _kSyncTab;

    return PopScope<Object?>(
      canPop: !isVideo,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && isVideo) _exitVideo();
      },
      child: HavenBackground(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _buildSyncBackdrop(isSync, _syncVisited),
            Scaffold(
        backgroundColor: isVideo ? Colors.black : Colors.transparent,
        // 网页 .shell 是 max-width: 960 + 左右 20 的 padding，
        // 平板/折叠屏上别把玻璃卡拉成一条 —— 这里限制到 920；
        // 视频页则放开到全宽，配 immersive 才是真全屏。
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isVideo ? double.infinity : 920.0,
            ),
            child: Column(
              children: <Widget>[
                // ★ 视频页把头部「折」成 0 高，而不是从 children 里删掉 ——
                //   删掉会让下面的 Expanded 换位置，七个页面的状态就全丢了。
                ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: isVideo ? 0.0 : 1.0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _collapse,
                      builder: (context, t, _) => _buildHeader(top, t),
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScroll,
                          child: _FadeThroughBody(
                            index: _index,
                            children: <Widget>[
                              HavenHomeView(onGo: _goTo),
                              const HavenDiaryView(),
                              const HavenMomentView(),
                              // ★ active 控制视频的播放 / 暂停：切走就停，别在后台烧电
                              SwipeVideoScreen(active: isVideo),
                              const HavenSyncView(),
                              const HavenLearnView(),
                            ],
                          ),
                        ),
                      ),
                      if (isVideo)
                        Positioned(
                          top: top + 10,
                          left: 14,
                          child: SpringTap(
                            onTap: _exitVideo,
                            pressedScale: 0.9,
                            child: Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.45),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                // 底部悬浮 dock —— 我的审美：糖果色药丸 + 弹簧指示块
                if (!isVideo) _buildDock(),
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

  /// 同频专属背景：kali.jpg + 自己的压暗渐变
  ///
  /// 只有在切到「同频」时才淡入；离开时淡出。
  /// 图片本身再走一次 frameBuilder 的淡入 —— 首帧没解码完不会闪黑，
  /// 解码完成后从透明慢慢显出来，也就是「缓冲 + 渐变」。
  Widget _buildSyncBackdrop(bool active, bool visited) {
    // 第一次进同频之前不建这张图，让它真的在切换时才解码、再淡入
    if (!visited) return const SizedBox.shrink();

    return IgnorePointer(
      // TweenAnimationBuilder 而不是 AnimatedOpacity：
      // 这一层是「第一次切到同频」才插进树里的，AnimatedOpacity 首帧
      // 会直接以 1 出现、不播动画；Tween 会从 0 开始，切换时才有淡入。
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: active ? 1 : 0),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(opacity: value, child: child);
        },
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              'assets/images/kali.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  child: child,
                );
              },
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Colors.transparent),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    const Color(0xFF140F1A).withValues(alpha: 0.55),
                    const Color(0xFF140F1A).withValues(alpha: 0.86),
                    HavenColors.bg,
                  ],
                  stops: const <double>[0.0, 0.55, 1.0],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.9),
                  radius: 1.1,
                  colors: <Color>[
                    HavenColors.rose.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: const AssetImage('assets/images/grain.png'),
                    repeat: ImageRepeat.repeat,
                    opacity: 0.6,
                  ),
                ),
              ),
            ),
          ],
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          HavenColors.rose.withValues(alpha: 0.32),
                          HavenColors.lavender.withValues(alpha: 0.26),
                        ],
                      ),
                      border: Border.all(
                        color: HavenColors.roseEdge.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text('♡',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.0,
                          color: HavenColors.rose,
                        )),
                  ),
                  const SizedBox(width: HavenSpace.xs),
                  Flexible(
                    child: Text(
                      'Her Haven',
                      style: HavenColors.brand,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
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
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                HavenColors.rose.withValues(alpha: 0.30),
                                HavenColors.lavender.withValues(alpha: 0.22),
                              ],
                            ),
                            borderRadius:
                                BorderRadius.circular(HavenColors.radiusPill),
                            border: Border.all(
                              color: HavenColors.roseEdge
                                  .withValues(alpha: 0.45),
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: HavenColors.rose.withValues(alpha: 0.28),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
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
      child: SizedBox(
        height: 66,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedScale(
              scale: active ? 1.16 : 1.0,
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
