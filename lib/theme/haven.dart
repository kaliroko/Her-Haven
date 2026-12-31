/// Her Haven 设计令牌 —— 全 App 唯一真相源
///
/// 来源：`Her Haven · 私密乌托邦` 原型网页的 CSS 变量。
/// 原来那套「米色纸 + 朱砂印章」整体换成「暗玻璃 + 玫瑰 + 薰衣草」。
///
/// ★ 为什么单独开一个文件而不是直接改 DiaryPalette：
///   DiaryPalette 有 197 个调用点。这里定义真值，DiaryPalette 全体**委托**
///   到这儿，于是旧界面一行不改就整体换皮，新界面直接用 HavenColors。
///   一处改色，两边同时生效。
///
/// ★ 深浅两套都留着：
///   原网页只有暗色，但这个 App 之前已经做了「跟随系统深浅色」。
///   暗色严格照网页来；浅色是同一套语言的「日光玻璃」版本 ——
///   玫瑰和薰衣草还是那两个，只是压在浅底上，所以各自调深以保证对比度。
///
/// ★ 玻璃 ≠ 半透明色：
///   网页的 `backdrop-filter: blur(20px)` 在 Flutter 里要
///   BackdropFilter + ImageFilter.blur 才有真玻璃感。
///   这里给的是**底色**，模糊由 GlassCard 负责。
///   拿不到模糊的地方（比如超长列表）退化成这个半透明底色也站得住。
library;

import 'package:flutter/material.dart';

/// 当前配色模式
enum HavenMode { dark, light }

class HavenColors {
  HavenColors._();

  // ══════════════════════════════════════════════════════════════════
  // 模式
  // ══════════════════════════════════════════════════════════════════

  static HavenMode _mode = HavenMode.dark;

  static HavenMode get mode => _mode;
  static bool get isDark => _mode == HavenMode.dark;
  static bool get isLight => _mode == HavenMode.light;

  /// 每帧由 MaterialApp.builder 同步系统亮度
  static void syncWith(Brightness brightness) {
    _mode = brightness == Brightness.light ? HavenMode.light : HavenMode.dark;
  }

  /// 测试 / 强制切换用
  static void force(HavenMode m) => _mode = m;

  // ══════════════════════════════════════════════════════════════════
  // 底 —— 「奶油白」主题
  //
  // 亮色不再只是"跟随系统的备选"，而是整个 App 的主皮肤：
  // 奶油白纸面 + 鼠尾草绿 + 燕麦金，干净、软糯、适合年轻女孩。
  // 暗色保留为「夜间模式」：同一套语言的夜色版。
  // ══════════════════════════════════════════════════════════════════

  /// 页面底色
  static Color get bg =>
      isDark ? const Color(0xFF1C191D) : const Color(0xFFFBF8F4);

  /// 比底色再深/再浅一档：卡片底、输入区、弹窗
  static Color get bgSoft =>
      isDark ? const Color(0xFF262126) : const Color(0xFFFFFFFF);

  /// 顶部光晕
  static Color get bgGlow =>
      isDark ? const Color(0xFF2E2830) : const Color(0xFFF4ECE3);

  /// 遮罩（弹窗背后的压暗）
  static Color get scrim => isDark
      ? const Color(0xFF1C191D).withValues(alpha: 0.82)
      : const Color(0xFF4A3A42).withValues(alpha: 0.22);

  // ══════════════════════════════════════════════════════════════════
  // 玻璃
  // ══════════════════════════════════════════════════════════════════

  /// 玻璃卡底色（模糊由 GlassCard 加，这里只是颜色）
  static Color get glass => isDark
      ? const Color(0xFF262126).withValues(alpha: 0.95)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.86);

  /// 更厚一点的一层：输入框、聊天区、次级面板
  static Color get glassSunken => isDark
      ? const Color(0xFF000000).withValues(alpha: 0.24)
      : const Color(0xFFF4EEE7);

  /// 玻璃描边
  static Color get glassBorder => isDark
      ? const Color(0xFFFFFFFF).withValues(alpha: 0.08)
      : const Color(0xFFE8DFD6);

  /// 细分隔线
  static Color get hairline => isDark
      ? const Color(0xFFFFFFFF).withValues(alpha: 0.07)
      : const Color(0xFFEDE6DE);

  /// 玻璃卡投影
  static List<BoxShadow> glassShadow({double lift = 1}) => <BoxShadow>[
        BoxShadow(
          color: isDark
              ? const Color(0xFF000000).withValues(alpha: 0.35)
              : const Color(0xFF6B4E3D).withValues(alpha: 0.08),
          blurRadius: 14 * lift,
          offset: Offset(0, 5 * lift),
        ),
      ];

  /// 不开背景模糊时用的「厚玻璃」底色
  static Color get glassOpaque => isDark
      ? const Color(0xFF262126).withValues(alpha: 0.97)
      : const Color(0xFFFFFFFF);

  // ══════════════════════════════════════════════════════════════════
  // 主强调色 —— 鼠尾草绿
  // ══════════════════════════════════════════════════════════════════

  /// 主强调色
  static Color get rose =>
      isDark ? const Color(0xFF8FBFAE) : const Color(0xFF5E8C7B);

  /// 按下 / hover 那一档
  static Color get roseDeep =>
      isDark ? const Color(0xFF6FA391) : const Color(0xFF46705F);

  /// 高亮底
  static Color get roseWash => isDark
      ? const Color(0xFF8FBFAE).withValues(alpha: 0.16)
      : const Color(0xFF5E8C7B).withValues(alpha: 0.10);

  /// 描边（选中的 chip、危险按钮）
  static Color get roseEdge => isDark
      ? const Color(0xFF8FBFAE).withValues(alpha: 0.45)
      : const Color(0xFF5E8C7B).withValues(alpha: 0.35);

  /// 玫瑰上的字 —— 暗色下用深梅色，浅色下用白
  static Color get onRose =>
      isDark ? const Color(0xFF3A1A22) : const Color(0xFFFFFFFF);

  // ══════════════════════════════════════════════════════════════════
  // 第二强调色 —— 燕麦金
  // ══════════════════════════════════════════════════════════════════

  /// 第二强调色：和玫瑰组成 135° 渐变
  static Color get lavender =>
      isDark ? const Color(0xFFC9B08A) : const Color(0xFFBFA277);

  /// 鼠尾草 → 燕麦 的对角渐变
  static LinearGradient get tintGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          rose.withValues(alpha: 0.04),
          lavender.withValues(alpha: 0.03),
        ],
      );

  // ══════════════════════════════════════════════════════════════════
  // 字
  // ══════════════════════════════════════════════════════════════════

  /// 主文字
  static Color get ink =>
      isDark ? const Color(0xFFF4F0EC) : const Color(0xFF3B3038);

  /// 次级文字
  static Color get inkSoft =>
      isDark ? const Color(0xFFCFC7C7) : const Color(0xFF655862);

  /// 弱化文字
  static Color get inkFaint =>
      isDark ? const Color(0xFF9B9296) : const Color(0xFF94868E);

  /// 页脚那种很轻的字（浅色下仍保证可读）
  static Color get inkGhost =>
      isDark ? const Color(0xFF80787C) : const Color(0xFFB4A7AE);

  /// 强调文字
  static Color get inkStrong => isDark
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF3B3038);

  // ══════════════════════════════════════════════════════════════════
  // 聊天
  // ══════════════════════════════════════════════════════════════════

  /// 对方气泡：浅色下奶油灰，暗色下白 8%
  static Color get bubbleOther => isDark
      ? const Color(0xFFFFFFFF).withValues(alpha: 0.08)
      : const Color(0xFFF2EBE4);

  /// 自己气泡：玫瑰高亮底
  static Color get bubbleMine => roseWash;

  /// 聊天输入区底
  static Color get chatInput => isDark
      ? const Color(0xFF000000).withValues(alpha: 0.40)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.92);

  // ══════════════════════════════════════════════════════════════════
  // 形状与间距 —— 网页 --radius: 12px
  // ══════════════════════════════════════════════════════════════════

  /// 卡片 —— 大圆角，现代柔和
  static const double radiusCard = 18;

  /// 次级面板 / 图片 / 输入框
  static const double radiusSm = 12;

  /// 输入框
  static const double radiusField = 12;

  /// 按钮 / chip
  static const double radiusChip = 10;

  /// 胶囊（头像、浮动提示）
  static const double radiusPill = 999;

  // ══════════════════════════════════════════════════════════════════
  // 背景遮罩 —— 网页 #bgOverlay
  //   linear-gradient(180deg, rgba(13,10,16,.5) 0%, rgba(13,10,16,.9) 60%, var(--bg-base) 100%)
  // ══════════════════════════════════════════════════════════════════

  /// 压在背景图上的那条渐变。上方留一点图，越往下越沉，最后完全接到底色，
  /// 这样内容区永远坐在实色上，卡片再透也读得清。
  static LinearGradient get overlayGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          bg.withValues(alpha: isDark ? 0.50 : 0.70),
          bg.withValues(alpha: isDark ? 0.90 : 0.88),
          bg,
        ],
        stops: const <double>[0.0, 0.60, 1.0],
      );

  /// 背景图本身的压暗/提亮层。网页是 filter: brightness(.65)，浅色模式反过来提亮。
  static Color get backdropVeil => isDark
      ? const Color(0xFF1A1026).withValues(alpha: 0.38)
      : const Color(0xFFFFFFFF).withValues(alpha: 0.66);

  /// 玫瑰投影色（极淡，不再发光）
  static Color get roseGlow => rose.withValues(alpha: isDark ? 0.25 : 0.14);

  // ══════════════════════════════════════════════════════════════════
  // 字体族
  //
  //   标题 / 题词 → 站酷快乐体 ZCOOLKuaiLe（OFL，圆润可爱，适合现代女性向）
  //   计时 / 统计数字 → 思源宋体子集 NotoSerifSC（等宽数字不抖）
  //   正文 / 标签 → 系统无衬线
  //
  // ★ 两种打包字体都是 OFL 开源，许可文件在 assets/fonts/ 下。
  // ★ 无衬线体故意不打包：完整中文无衬线 10MB+，声明的族名在 iOS 有、
  //   Android 上没有，Flutter 会优雅回退到系统默认中文字体。
  // ══════════════════════════════════════════════════════════════════

  /// 标题显示体 —— 思源宋体子集：轻、雅、有杂志感
  static const String serif = 'NotoSerifSC';

  /// 数字等宽衬线（计时 / 统计数字）—— 思源宋体子集
  static const String num = 'NotoSerifSC';

  /// 无衬线体（正文、标签、按钮）
  static const String sans = 'PingFang SC';

  // ══════════════════════════════════════════════════════════════════
  // 文字样式 —— 字号/字距严格照网页
  // ══════════════════════════════════════════════════════════════════

  /// .brand h1 —— 26px / 字距 3 / 纯白
  static TextStyle get brand => TextStyle(
        fontFamily: serif,
        fontSize: 26,
        height: 1.2,
        fontWeight: FontWeight.w300,
        letterSpacing: 2,
        color: inkStrong,
      );

  /// .brand p —— 11px / 字距 3 / 玫瑰
  static TextStyle get brandSub => TextStyle(
        fontFamily: sans,
        fontSize: 11.5,
        height: 1.4,
        letterSpacing: 2,
        color: rose,
      );

  /// .view-title —— 22px 衬线标题
  static TextStyle get viewTitle => TextStyle(
        fontFamily: serif,
        fontSize: 21,
        height: 1.35,
        fontWeight: FontWeight.w300,
        letterSpacing: 1,
        color: inkStrong,
      );

  /// .view-title small —— 12px 弱化注解
  static TextStyle get viewTitleNote => TextStyle(
        fontFamily: sans,
        fontSize: 12,
        height: 1.5,
        letterSpacing: 0,
        color: inkFaint,
      );

  /// .hero h2 —— 26px
  static TextStyle get heroTitle => TextStyle(
        fontFamily: serif,
        fontSize: 26,
        height: 1.35,
        fontWeight: FontWeight.w300,
        letterSpacing: 1.6,
        color: inkStrong,
      );

  /// .eyebrow —— 11.5px 大写字距
  static TextStyle get eyebrow => TextStyle(
        fontFamily: sans,
        fontSize: 11.5,
        height: 1.5,
        letterSpacing: 1.6,
        color: inkFaint,
      );

  /// .hero .sub —— 13.5px / 行高 1.8
  static TextStyle get body => TextStyle(
        fontFamily: sans,
        fontSize: 13.5,
        height: 1.8,
        letterSpacing: 0.3,
        color: inkSoft,
      );

  /// .entry-note —— 正文
  static TextStyle get bodyOnGlass => TextStyle(
        fontFamily: sans,
        fontSize: 13.5,
        height: 1.8,
        letterSpacing: 0.3,
        color: inkSoft,
      );

  /// 小字注解（12.5px）
  static TextStyle get small => TextStyle(
        fontFamily: sans,
        fontSize: 12.5,
        height: 1.7,
        letterSpacing: 0.4,
        color: inkFaint,
      );

  /// 标签 / 按钮（13px）
  static TextStyle get label => TextStyle(
        fontFamily: sans,
        fontSize: 13,
        height: 1.4,
        letterSpacing: 1,
        color: inkSoft,
      );

  /// 标题下的说明（12.5px）
  static TextStyle get caption => TextStyle(
        fontFamily: sans,
        fontSize: 12.5,
        height: 1.75,
        letterSpacing: 0.4,
        color: inkFaint,
      );

  /// .quick-timer / .sync-timer-val —— 衬线等宽数字
  static TextStyle timer({double size = 36, Color? color}) => TextStyle(
        fontFamily: num,
        fontSize: size,
        height: 1.1,
        fontWeight: FontWeight.w300,
        letterSpacing: 2,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        color: color ?? inkStrong,
      );

  /// .mini b —— 14px
  static TextStyle get cardTitle => TextStyle(
        fontFamily: sans,
        fontSize: 14.5,
        height: 1.4,
        letterSpacing: 0.6,
        color: inkStrong,
      );

  /// .stat b —— 28px 衬线数字
  static TextStyle get statNumber => TextStyle(
        fontFamily: num,
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w300,
        letterSpacing: 1,
        color: inkStrong,
      );

  /// 页脚 / 免责声明（12px，抬到能读的对比度）
  static TextStyle get footnote => TextStyle(
        fontFamily: sans,
        fontSize: 12,
        height: 1.7,
        letterSpacing: 0.4,
        color: inkGhost,
      );
}

/// 4pt 间距刻度 —— 告别 6/10/14/18 这种"凭手感"的数字
class HavenSpace {
  HavenSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  /// 页面左右安全边距
  static const double page = 20;
}
