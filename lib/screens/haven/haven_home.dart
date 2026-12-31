/// 首页 —— 网页 hero + quick-panel + grid4 + tip 的 1:1 还原
///
/// 网页结构（.hero / .quick-panel / .grid4 / .tip）在手机上就是一条竖排列表，
/// 宽度断点和网页的 @media (max-width:760px) 一致：窄屏时 hero 竖排、图片在上。
library;

import 'package:flutter/material.dart';

import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/handwriting_text.dart';
import '../../widgets/haven_widgets.dart';
import '../../widgets/spring_tap.dart';
import '../chat_screen.dart';

class HavenHomeView extends StatefulWidget {
  const HavenHomeView({super.key, required this.onGo});

  /// 跳到对应模块（下标和 HavenShell 的 tab 顺序一致）
  final ValueChanged<int> onGo;

  @override
  State<HavenHomeView> createState() => _HavenHomeViewState();
}

class _HavenHomeViewState extends State<HavenHomeView> {
  // ── 同频卡片上的两张动漫头像 ────────────────────────────────────────
  int _seedA = DateTime.now().millisecondsSinceEpoch;
  late int _seedB = _seedA + 17;

  static const List<String> _moeNames = <String>['月亮船', 'Sappho', '薄荷', '晚风'];

  void _shuffleResonance() {
    setState(() {
      _seedA = DateTime.now().millisecondsSinceEpoch;
      _seedB = _seedA + 17;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width < 760;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, 6, HavenSpace.page, HavenSpace.xxxl + bottom),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: <Widget>[
        FadeUpIn(child: _buildHero(narrow)),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
          delay: const Duration(milliseconds: 60),
          child: _buildChatCard(),
        ),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
            delay: const Duration(milliseconds: 110), child: _buildQuick()),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(delay: const Duration(milliseconds: 170), child: _buildGrid()),
        const SizedBox(height: HavenSpace.xl),
        FadeUpIn(
          delay: const Duration(milliseconds: 220),
          child: HavenTip(
            title: '给你的一张小便签',
            body: '女孩，请把自己的感受放在第一位。任何让你感到疼痛、异常出血或持续不适的情况，'
                '都不是「忍一忍就好」。欲望也一样：先问一句想不想，再伸手；'
                '任何时候都可以停下来。',
          ),
        ),
        const SizedBox(height: HavenSpace.xxl),
        Text(
          '♡ Her Haven · 只属于你',
          textAlign: TextAlign.center,
          style: HavenColors.footnote,
        ),
        const SizedBox(height: HavenSpace.sm),
      ],
    );
  }

  // ── 聊天室入口 ───────────────────────────────────────────────────

  Future<void> _openChatRoom() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChatScreen()),
    );
  }

  Widget _buildChatCard() {
    return RepaintBoundary(
      child: SpringTap(
        onTap: _openChatRoom,
        pressedScale: 0.98,
        child: Container(
          padding: const EdgeInsets.all(HavenSpace.md),
        decoration: BoxDecoration(
          color: HavenColors.glass,
          borderRadius: BorderRadius.circular(HavenColors.radiusCard),
          border: Border.all(color: HavenColors.glassBorder),
          boxShadow: HavenColors.glassShadow(lift: 0.8),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    HavenColors.rose.withValues(alpha: 0.28),
                    HavenColors.lavender.withValues(alpha: 0.22),
                  ],
                ),
                border: Border.all(
                  color: HavenColors.roseEdge.withValues(alpha: 0.55),
                ),
              ),
              child: Icon(
                Icons.forum_rounded,
                size: 20,
                color: HavenColors.rose,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          '姐妹聊天室',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HavenColors.cardTitle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // 静态小圆点：常驻的脉冲动画会一直排帧，滚动时白耗
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: HavenColors.rose,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: HavenColors.rose.withValues(alpha: 0.5),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '加密房间 · 图片、表情、回复、撤回',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HavenColors.small,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
                Icons.arrow_forward_ios,
                size: 13,
                color: HavenColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── hero ─────────────────────────────────────────────────────────

  /// 现在是「杂志封面」式横幅：动漫图铺满，文字压在底部渐变上。
  /// 高度从原来的 ~500 收到 320，随机动漫图还在，右上角照样能换一张。
  Widget _buildHero(bool narrow) {
    return Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HavenColors.radiusCard + 1.5),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            HavenColors.rose.withValues(alpha: 0.55),
            HavenColors.lavender.withValues(alpha: 0.35),
            HavenColors.glassBorder,
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(HavenColors.radiusCard),
        child: MoeImagePanel(
          width: double.infinity,
          height: 300,
          radius: HavenColors.radiusCard,
          overlay: _buildHeroOverlay(narrow),
        ),
      ),
    );
  }

  Widget _buildHeroOverlay(bool narrow) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0x00140F1A),
                Color(0x8C140F1A),
                Color(0xD9140F1A),
                Color(0xFF140F1A),
              ],
              stops: <double>[0.12, 0.42, 0.70, 1.0],
            ),
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 16,
          child: Column(
            crossAxisAlignment:
                narrow ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              HavenEyebrow(
                '♡ 秘密花园 · 只属于你',
                color: Colors.white.withValues(alpha: 0.78),
              ),
              const SizedBox(height: HavenSpace.xs),
              HandwritingText(
                lines: const <String>[
                  '全然的接纳与共振',
                  '把心事写进柔软的夜',
                  '喜欢你，是我的本能',
                ],
                loop: true,
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: HavenColors.heroTitle.copyWith(
                  fontSize: narrow ? 23 : 27,
                  color: Colors.white,
                ),
                charDuration: const Duration(milliseconds: 108),
                holdDuration: const Duration(milliseconds: 2200),
                showPenTip: false,
              ),
              const SizedBox(height: 6),
              Text(
                '这里没有男性的凝视，也没有世俗的评判。记录你的情绪、探索身体的愉悦、'
                '寻找同频的姐妹。想要什么、想被怎样对待, 释放自己的性，都可以写下来 —— '
                '身体的感受不需要理由，也不需要向谁解释。',
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: HavenColors.body.copyWith(
                  fontSize: 12.5,
                  height: 1.65,
                  color: const Color(0xFFEDE6F2),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment:
                    narrow ? WrapAlignment.center : WrapAlignment.start,
                children: <Widget>[
                  HavenButton(
                    label: '写下私语',
                    height: 40,
                    onPressed: () => widget.onGo(1),
                  ),
                  HavenButton(
                    label: '健康科普',
                    type: HavenButtonType.ghost,
                    height: 40,
                    onPressed: () => widget.onGo(5),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── quick panel ──────────────────────────────────────────────────

  Widget _buildQuick() {
    final resonanceCard = GlassCard(
      padding: const EdgeInsets.all(HavenSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: HavenColors.roseWash,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: HavenColors.roseEdge.withValues(alpha: 0.4),
                  ),
                ),
                child: Icon(Icons.favorite_rounded,
                    size: 17, color: HavenColors.rose),
              ),
              const SizedBox(width: HavenSpace.sm),
              Expanded(
                child: Text(
                  '同频共振',
                  style: TextStyle(
                    fontFamily: HavenColors.serif,
                    fontSize: 17,
                    height: 1.3,
                    letterSpacing: 0.5,
                    color: HavenColors.inkStrong,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: HavenSpace.xs),
          Text('找懂你的姐妹，也可以一起共振', style: HavenColors.small),
          const SizedBox(height: HavenSpace.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SpringTap(
                onTap: _shuffleResonance,
                pressedScale: 0.95,
                child: MoeAvatar(seed: _seedA, size: 52),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  '♡',
                  style: TextStyle(
                    fontFamily: HavenColors.serif,
                    fontSize: 16,
                    color: HavenColors.rose,
                  ),
                ),
              ),
              MoeAvatar(seed: _seedB, size: 52),
            ],
          ),
          const SizedBox(height: HavenSpace.sm),
          Text(
            _moeNames[_seedA % _moeNames.length] + ' 正在附近',
            textAlign: TextAlign.center,
            style: HavenColors.small,
          ),
          const SizedBox(height: HavenSpace.sm),
          HavenButton(
            label: '进入空间',
            type: HavenButtonType.ghost,
            expand: true,
            height: 44,
            onPressed: () => widget.onGo(4),
          ),
        ],
      ),
    );

    return resonanceCard;
  }

  // ── grid4 ────────────────────────────────────────────────────────

  Widget _buildGrid() {
    final items = <Widget>[
      HavenMiniCard(
        index: '01',
        title: '私语日记',
        subtitle: '情绪与感受记录',
        icon: Icons.edit_rounded,
        onTap: () => widget.onGo(1),
      ),
      HavenMiniCard(
        index: '02',
        title: '自慰时刻',
        subtitle: '私密欢愉 · 详细记录',
        icon: Icons.nightlight_round,
        onTap: () => widget.onGo(2),
      ),
      HavenMiniCard(
        index: '03',
        title: '健康知识',
        subtitle: '女性自爱与保护',
        icon: Icons.spa_rounded,
        onTap: () => widget.onGo(5),
      ),
      HavenMiniCard(
        index: '04',
        title: '影像时刻',
        subtitle: '上下滑动的私藏',
        icon: Icons.play_circle_fill_rounded,
        onTap: () => widget.onGo(3),
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: HavenSpace.sm,
      crossAxisSpacing: HavenSpace.sm,
      childAspectRatio: 1.3,
      children: items,
    );
  }
}
