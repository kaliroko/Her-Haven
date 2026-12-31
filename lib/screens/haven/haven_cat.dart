/// 像素猫 · 云养猫（温馨小房间版）
///
/// 用代码画的 2D 像素猫（三花配色，原型参考工程根目录的像素猫图）：
/// 不需要 3D 建模、也不需要额外贴图 —— 猫、温馨小房间、温暖的床、
/// 地板上的猫毛，全部在 CustomPainter 里按像素格绘制。
/// 动画用「部件变换」实现（2D 骨骼式）：呼吸缩放、尾巴摆动、眨眼、
/// 喂食时弹跳、在房间里随意走动、睡觉时打鼾冒 Zzz。
///
/// 状态：饱食 / 心情 / 整洁 / 掉毛 / 小鱼干 / 经验等级，全部只存本机。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/haven_widgets.dart';

/// 猫的调色板（三花：奶油 + 橘 + 棕 + 粉，轮廓深棕）
class _CatColors {
  static const Color cream = Color(0xFFF7EDD9);
  static const Color orange = Color(0xFFE8A45C);
  static const Color brown = Color(0xFF80604C);
  static const Color pink = Color(0xFFF0B2BA);
  static const Color outline = Color(0xFF3D2B22);
  static const Color eye = Color(0xFF2A211B);
  static const Color blush = Color(0xFFF3BFC2);

  // 温馨小房间
  static const Color wall = Color(0xFFF7ECDD);
  static const Color wallShade = Color(0xFFEADBC7);
  static const Color floor = Color(0xFFDCC7AC);
  static const Color floorShade = Color(0xFFCDB494);
  static const Color window = Color(0xFFBFD8E0);
  static const Color sky = Color(0xFFE8F2F7);
  static const Color mat = Color(0xFFC3D6C6);
  static const Color bedFrame = Color(0xFF8A6A4E);
  static const Color quilt = Color(0xFFE9C79A);
  static const Color pillow = Color(0xFFFFF6E6);
  static const Color fur = Color(0x8F6B4A38);
}

class _CatState {
  double hunger = 78;
  double mood = 72;
  double clean = 88;
  double fur = 10; // 掉毛 / 地板脏乱 0~100，越高越需要打扫
  int exp = 0;
  int fish = 12;
  DateTime last = DateTime.now();

  bool get isSleepy => mood < 25 || hunger < 12;

  int get level => 1 + exp ~/ 40;

  bool get messy => fur > 55;

  String get title {
    final lv = level;
    if (lv <= 1) return '见习铲屎官';
    if (lv <= 2) return '合格铲屎官';
    if (lv <= 4) return '资深铲屎官';
    if (lv <= 6) return '猫猫的心上人';
    return '猫奴大师';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'hunger': hunger,
        'mood': mood,
        'clean': clean,
        'fur': fur,
        'exp': exp,
        'fish': fish,
        'last': last.toIso8601String(),
      };

  static _CatState fromJson(Map<String, dynamic> m) {
    final s = _CatState();
    s.hunger = (m['hunger'] as num?)?.toDouble() ?? 78;
    s.mood = (m['mood'] as num?)?.toDouble() ?? 72;
    s.clean = (m['clean'] as num?)?.toDouble() ?? 88;
    s.fur = (m['fur'] as num?)?.toDouble() ?? 10;
    s.exp = (m['exp'] as num?)?.toInt() ?? 0;
    s.fish = (m['fish'] as num?)?.toInt() ?? 12;
    s.last = DateTime.tryParse((m['last'] ?? '').toString()) ?? DateTime.now();
    return s;
  }

  /// 离开多久，状态就掉多少（按小时衰减）；猫也在掉毛，小鱼干会长
  void applyDecay() {
    final minutes = DateTime.now().difference(last).inMinutes;
    if (minutes > 0) {
      final hours = minutes / 60.0;
      hunger = (hunger - hours * 3.0).clamp(0, 100);
      mood = (mood - hours * 2.0).clamp(0, 100);
      clean = (clean - hours * 1.5).clamp(0, 100);
      fur = (fur + hours * 4.0).clamp(0, 100);
      final grown = minutes ~/ 25;
      if (grown > 0) fish = (fish + grown).clamp(0, 99);
    }
    last = DateTime.now();
  }
}

class HavenCatView extends StatefulWidget {
  const HavenCatView({super.key});

  @override
  State<HavenCatView> createState() => _HavenCatViewState();
}

class _HavenCatViewState extends State<HavenCatView>
    with TickerProviderStateMixin {
  static const String _kKey = 'haven.cat.v1';

  final _CatState _cat = _CatState();
  final math.Random _rnd = math.Random();
  bool _loading = true;
  bool _eyesClosed = false;
  bool _sleeping = false;

  /// 手指拖猫的位移，松手后用 _back 弹回
  Offset _dragOffset = Offset.zero;

  // ── 房间内随意走动 ────────────────────────────────────────────
  // 猫的位置用「22×18 的像素网格坐标」表示。
  Offset _catPos = const Offset(11, 15);
  Offset _catFrom = const Offset(11, 15);
  Offset _catTo = const Offset(11, 15);
  bool _roaming = false;

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  late final AnimationController _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  late final AnimationController _tail = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat(reverse: true);

  late final AnimationController _roam = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  /// 环境循环（12 秒）：云飘、窗光呼吸、灰尘飘、毛球滚、Zzz 浮动
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  /// 点击 / 抚摸时冒出的爱心
  late final AnimationController _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// 偶尔伸个懒腰
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  Timer? _blinkTimer;
  Timer? _roamTimer;
  Timer? _stretchTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _blinkTimer = Timer.periodic(const Duration(milliseconds: 3500), (_) {
      if (!mounted || _sleeping) return;
      setState(() => _eyesClosed = true);
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (mounted) setState(() => _eyesClosed = false);
      });
    });
    _roamTimer = Timer.periodic(const Duration(seconds: 4), (_) => _wander());
    _stretchTimer = Timer.periodic(const Duration(seconds: 11), (_) {
      if (!mounted || _sleeping || _roaming) return;
      _stretch.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _roamTimer?.cancel();
    _stretchTimer?.cancel();
    _ambient.dispose();
    _heart.dispose();
    _stretch.dispose();
    _breath.dispose();
    _jump.dispose();
    _tail.dispose();
    _roam.dispose();
    _back.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kKey);
      if (raw != null && raw.isNotEmpty) {
        final m = jsonDecode(raw);
        if (m is Map) {
          final loaded = _CatState.fromJson(m.cast<String, dynamic>());
          _cat.hunger = loaded.hunger;
          _cat.mood = loaded.mood;
          _cat.clean = loaded.clean;
          _cat.fur = loaded.fur;
          _cat.exp = loaded.exp;
          _cat.fish = loaded.fish;
          _cat.last = loaded.last;
        }
      }
    } catch (_) {
      // 存档坏了就从头养
    }
    _cat.applyDecay();
    if (!mounted) return;
    setState(() => _loading = false);
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKey, jsonEncode(_cat.toJson()));
    } catch (_) {
      // 存不了也不影响玩
    }
  }

  void _bounce() => _jump.forward(from: 0);

  // ── 走动 ────────────────────────────────────────────────────────

  /// 每 4 秒挑一个房间里的随机点走过去（睡觉/被拖着/正在走就跳过）
  void _wander() {
    if (!mounted || _loading || _sleeping || _roaming) return;
    if (_dragOffset != Offset.zero) return;
    _goToRandomSpot();
  }

  void _goToRandomSpot() {
    // 房间地面范围：x 2~19，y 13~16（y 越小越靠后）
    final nx = 2.0 + _rnd.nextDouble() * 17.0;
    final ny = 13.0 + _rnd.nextDouble() * 3.0;
    setState(() {
      _catFrom = _catPos;
      _catTo = Offset(nx, ny);
      _roaming = true;
      _sleeping = false;
      _breath.repeat(reverse: true);
      _tail.repeat(reverse: true);
    });
    _roam.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _catPos = _catTo;
        _roaming = false;
        // 走动会掉一点毛
        _cat.fur = (_cat.fur + 1.5).clamp(0, 100);
      });
      _save();
    });
  }

  Future<void> _feed() async {
    if (_cat.fish <= 0) {
      showHavenToast(context, '小鱼干不够了，摸摸它或等一会儿会掉出来');
      return;
    }
    setState(() {
      _cat.fish -= 1;
      _cat.hunger = (_cat.hunger + 22).clamp(0, 100);
      _cat.mood = (_cat.mood + 4).clamp(0, 100);
      _cat.exp += 3;
      _cat.last = DateTime.now();
    });
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '吃掉一条小鱼干，饱食 +22');
  }

  void _heartPop() {
    if (_sleeping) {
      _wakeByTouch();
    }
    _heart.forward(from: 0);
  }

  Future<void> _pet() async {
    _heart.forward(from: 0);
    var gotFish = false;
    setState(() {
      _cat.mood = (_cat.mood + 14).clamp(0, 100);
      _cat.exp += 2;
      if (_rnd.nextInt(4) == 0 && _cat.fish < 99) {
        _cat.fish += 1;
        gotFish = true;
      }
      _cat.last = DateTime.now();
    });
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(
        context, gotFish ? '呼噜呼噜……还在沙发缝里捡到一条小鱼干' : '呼呼……它很享受');
  }

  Future<void> _bath() async {
    setState(() {
      _cat.clean = (_cat.clean + 35).clamp(0, 100);
      _cat.mood = (_cat.mood - 3).clamp(0, 100);
      _cat.exp += 4;
      _cat.last = DateTime.now();
    });
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '洗得香香的，整洁 +35');
  }

  /// 打扫卫生：把地板上的猫毛扫干净
  Future<void> _sweep() async {
    if (_cat.fur <= 1) {
      showHavenToast(context, '地板很干净，暂时不用扫');
      return;
    }
    setState(() {
      _cat.fur = (_cat.fur - 35).clamp(0, 100);
      _cat.exp += 3;
      _cat.last = DateTime.now();
    });
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '把地板的猫毛扫干净了，掉毛 -35');
  }

  /// 逗猫：随便跑到房间另一个角落
  Future<void> _play() async {
    if (_roaming) return;
    setState(() {
      _cat.mood = (_cat.mood + 18).clamp(0, 100);
      _cat.hunger = (_cat.hunger - 6).clamp(0, 100);
      _cat.clean = (_cat.clean - 6).clamp(0, 100);
      _cat.exp += 5;
      _cat.last = DateTime.now();
    });
    _goToRandomSpot();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '追着逗猫棒跑了一圈，心情 +18');
  }

  /// 睡觉时被拖 / 被摸 → 吵醒
  void _wakeByTouch() {
    setState(() {
      _sleeping = false;
      _breath.repeat(reverse: true);
      _tail.repeat(reverse: true);
    });
    showHavenToast(context, '被吵醒啦，它伸了个懒腰');
  }

  /// 睡觉 / 起床
  Future<void> _toggleSleep() async {
    setState(() {
      _sleeping = !_sleeping;
      if (_sleeping) {
        _cat.mood = (_cat.mood + 6).clamp(0, 100);
        _breath.stop();
        _tail.stop();
      } else {
        _breath.repeat(reverse: true);
        _tail.repeat(reverse: true);
      }
    });
    await _save();
    if (!mounted) return;
    showHavenToast(context, _sleeping ? '嘘——它睡着了' : '它伸了个懒腰醒了');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;

    if (_loading) {
      return const Center(child: HavenPulse());
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, 6, HavenSpace.page, 30 + bottom),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: <Widget>[
        FadeUpIn(
          child: HavenSectionTitle(
            title: '我的猫',
            note: '像素猫 · 本机存档',
          ),
        ),
        FadeUpIn(
          delay: const Duration(milliseconds: 40),
          child: _buildCatCard(),
        ),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
          delay: const Duration(milliseconds: 80),
          child: _buildActions(),
        ),
        const SizedBox(height: HavenSpace.md),
        Text(
          '可以直接用手拖它 · 睡觉时拖它会吵醒 · 把小鱼干拖到它身上就喂了\n'
          '猫猫会在小房间里到处走、也会掉毛，记得打扫；所有数据只存在本机。',
          textAlign: TextAlign.center,
          style: HavenColors.footnote,
        ),
      ],
    );
  }

  Widget _buildCatCard() {
    return GlassCard(
      padding: const EdgeInsets.all(HavenSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('小满', style: HavenColors.viewTitle),
              const SizedBox(width: 8),
              Text('Lv.${_cat.level} · ${_cat.title}',
                  style: HavenColors.small),
              const Spacer(),
              Draggable<String>(
                data: 'fish',
                feedback: Icon(Icons.set_meal_rounded,
                    size: 30, color: HavenColors.rose),
                childWhenDragging: Opacity(
                  opacity: 0.35,
                  child: Icon(Icons.set_meal_rounded,
                      size: 16, color: HavenColors.rose),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.set_meal_rounded,
                        size: 16, color: HavenColors.rose),
                    const SizedBox(width: 4),
                    Text('${_cat.fish}', style: HavenColors.cardTitle),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: HavenSpace.sm),
          Center(
            child: DragTarget<String>(
              onWillAcceptWithDetails: (_) => _cat.fish > 0,
              onAcceptWithDetails: (_) => _feed(),
              builder: (context, candidate, rejected) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _heartPop,
                  onPanStart: (_) {
                    _back.stop();
                    if (_sleeping) _wakeByTouch();
                    if (_roaming) {
                      _roam.stop();
                      _catPos = _catTo;
                      _roaming = false;
                    }
                  },
                  onPanUpdate: (d) {
                    setState(() {
                      _dragOffset = Offset(
                        (_dragOffset.dx + d.delta.dx).clamp(-90.0, 90.0),
                        (_dragOffset.dy + d.delta.dy).clamp(-70.0, 70.0),
                      );
                    });
                  },
                  onPanEnd: (_) {
                    _back.forward(from: 0).whenComplete(() {
                      if (mounted) setState(() => _dragOffset = Offset.zero);
                    });
                  },
                  child: AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[
                      _breath,
                      _jump,
                      _tail,
                      _roam,
                      _back,
                      _ambient,
                      _heart,
                      _stretch
                    ]),
                    builder: (context, _) {
                      final b = _breath.value;
                      final t = _jump.value;
                      final tail = _tail.value;
                      final roaming = _roam.value;
                      final back = _back.value;

                      final jumpY = -10.0 * math.sin(math.pi * t);
                      final pos = _roaming
                          ? Offset.lerp(_catFrom, _catTo, roaming)!
                          : _catPos;
                      final facingLeft =
                          _roaming && (_catTo.dx < _catFrom.dx);
                      final drag = _dragOffset * (1 - back);
                      // 伸懒腰：身体拉长一点、头压低
                      final stretchV = math.sin(math.pi * _stretch.value);

                      return Transform.translate(
                        offset: Offset(drag.dx, drag.dy + jumpY),
                        child: Transform.scale(
                          scaleX: (1 - 0.012 * b) *
                              (facingLeft ? -1 : 1) *
                              (1 - 0.02 * stretchV),
                          scaleY: 1 + 0.018 * b + 0.06 * stretchV,
                          child: CustomPaint(
                            size: const Size(240, 190),
                            painter: _PixelCatPainter(
                              eyesClosed: _sleeping ||
                                  _eyesClosed ||
                                  _cat.isSleepy ||
                                  stretchV > 0.6,
                              tailAngle: (tail - 0.5) * 0.5,
                              happy: _cat.mood > 70 && !_sleeping,
                              sleeping: _sleeping,
                              walking: _roaming,
                              walkPhase: _roam.value,
                              catPos: pos,
                              fur: _cat.fur,
                              ambient: _ambient.value,
                              heart: _heart.value,
                              stretch: stretchV,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: HavenSpace.md),
          _bar('饱食', _cat.hunger),
          const SizedBox(height: 10),
          _bar('心情', _cat.mood),
          const SizedBox(height: 10),
          _bar('整洁', _cat.clean),
          const SizedBox(height: 10),
          _bar('掉毛', _cat.fur),
          if (_cat.messy)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '地板上的毛有点多了，记得打扫一下',
                style: HavenColors.small,
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(String label, double value) {
    return Row(
      children: <Widget>[
        SizedBox(width: 34, child: Text(label, style: HavenColors.small)),
        const SizedBox(width: 8),
        Expanded(child: HavenBar(value: value / 100, height: 8)),
        const SizedBox(width: 10),
        SizedBox(
          width: 34,
          child: Text('${value.round()}',
              textAlign: TextAlign.right, style: HavenColors.small),
        ),
      ],
    );
  }

  Widget _buildActions() {
    return GlassCard(
      padding: const EdgeInsets.all(HavenSpace.md),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: HavenButton(
                  label: '喂小鱼干',
                  height: 44,
                  onPressed: _feed,
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              Expanded(
                child: HavenButton(
                  label: '摸摸',
                  type: HavenButtonType.ghost,
                  height: 44,
                  onPressed: _pet,
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              Expanded(
                child: HavenButton(
                  label: '洗澡',
                  type: HavenButtonType.ghost,
                  height: 44,
                  onPressed: _bath,
                ),
              ),
            ],
          ),
          const SizedBox(height: HavenSpace.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: HavenButton(
                  label: '逗猫',
                  type: HavenButtonType.ghost,
                  height: 44,
                  onPressed: _play,
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              Expanded(
                child: HavenButton(
                  label: _sleeping ? '叫醒' : '睡觉',
                  type: HavenButtonType.ghost,
                  height: 44,
                  onPressed: _toggleSleep,
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              Expanded(
                child: HavenButton(
                  label: '打扫',
                  type: HavenButtonType.ghost,
                  height: 44,
                  onPressed: _sweep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// 像素猫 + 温馨小房间绘制（2D 部件变换，不需要建模）
// ══════════════════════════════════════════════════════════════════

class _PixelCatPainter extends CustomPainter {
  const _PixelCatPainter({
    required this.eyesClosed,
    required this.tailAngle,
    required this.happy,
    required this.sleeping,
    required this.walking,
    required this.walkPhase,
    required this.catPos,
    required this.fur,
    required this.ambient,
    required this.heart,
    required this.stretch,
  });

  final bool eyesClosed;
  final double tailAngle;
  final bool happy;
  final bool sleeping;
  final bool walking;
  final double walkPhase;

  /// 猫在房间里的位置（22×18 网格坐标）
  final Offset catPos;

  /// 掉毛 / 脏乱 0~100
  final double fur;

  /// 12 秒环境循环 0~1
  final double ambient;

  /// 爱心动画 0~1
  final double heart;

  /// 伸懒腰 0~1（正弦）
  final double stretch;

  @override
  void paint(Canvas canvas, Size size) {
    const int cols = 22;
    const int rows = 18;
    final double u = math.min(size.width / cols, size.height / rows);
    final Paint p = Paint();

    void pxbg(int x, int y, Color c) {
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), p);
    }

    // ── 房间：墙 + 小窗 + 地板 ─────────────────────────────────
    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < cols; x++) {
        pxbg(x, y, y >= 12 ? _CatColors.floor : _CatColors.wall);
      }
    }
    for (int x = 0; x < cols; x++) {
      if (x % 5 == 0) pxbg(x, 12, _CatColors.floorShade);
    }
    // 小窗 + 窗外天光
    for (int x = 2; x <= 6; x++) {
      for (int y = 1; y <= 4; y++) {
        pxbg(x, y, (x == 2 || x == 6 || y == 1 || y == 4)
            ? _CatColors.wallShade
            : _CatColors.window);
      }
    }
    for (int x = 3; x <= 5; x++) pxbg(x, 3, _CatColors.sky);
    // 云在窗里飘（12 秒一个来回）
    final int cloudX =
        3 + ((math.sin(ambient * math.pi * 2) * 0.5 + 0.5) * 2).round();
    pxbg(cloudX.clamp(3, 4), 2, const Color(0xFFFFFFFF));
    pxbg((cloudX + 1).clamp(3, 5), 2, const Color(0xFFFFFFFF));

    // ── 温暖的床（左侧，被子 + 枕头 + 床架）───────────────────
    for (int x = 1; x <= 6; x++) {
      pxbg(x, 13, _CatColors.quilt);
      pxbg(x, 14, _CatColors.quilt);
    }
    pxbg(2, 12, _CatColors.pillow);
    pxbg(3, 12, _CatColors.pillow);
    for (int x = 1; x <= 6; x++) pxbg(x, 15, _CatColors.bedFrame);
    pxbg(0, 15, _CatColors.bedFrame);
    pxbg(7, 15, _CatColors.bedFrame);

    // ── 小垫子 ────────────────────────────────────────────────
    for (int x = 13; x <= 19; x++) pxbg(x, 16, _CatColors.mat);
    for (int x = 14; x <= 18; x++) pxbg(x, 15, _CatColors.mat);

    // ── 地板上的猫毛（数量随掉毛值变化）───────────────────────
    if (fur > 1) {
      final n = (fur / 100 * 26).round().clamp(0, 26);
      final rnd = math.Random(7);
      for (int i = 0; i < n; i++) {
        final fx = rnd.nextInt(cols);
        final fy = 12 + rnd.nextInt(6);
        pxbg(fx, fy, _CatColors.fur);
      }
    }

    // ── 窗光落在地板上，慢慢呼吸 ───────────────────────────────
    final double light = 0.05 + 0.05 * (0.5 + 0.5 * math.sin(ambient * math.pi * 2));
    p.color = Colors.white.withValues(alpha: light);
    canvas.drawRect(Rect.fromLTWH(2 * u, 12 * u, 6 * u, 6 * u), p);

    // ── 灰尘在光里缓缓飘 ───────────────────────────────────────
    for (int i = 0; i < 5; i++) {
      final double ph = (ambient + i * 0.19) % 1.0;
      final double dx =
          3.0 + i * 3.3 + math.sin((ambient + i) * math.pi * 2) * 1.1;
      final double dy = 1.5 + ph * 10.0;
      p.color = const Color(0xFFFFFFFF).withValues(alpha: 0.55 * (1 - ph));
      canvas.drawRect(Rect.fromLTWH(dx * u, dy * u, u * 0.6, u * 0.6), p);
    }

    // ── 小毛球在垫子边上滚来滚去 ───────────────────────────────
    final double ballX = 16.0 + 2.2 * math.sin(ambient * math.pi * 4);
    final int bx = ballX.round();
    pxbg(bx, 14, _CatColors.orange);
    pxbg(bx + 1, 14, _CatColors.orange);
    pxbg(bx, 15, _CatColors.brown);

    // ── 猫 ────────────────────────────────────────────────────
    void px(int x, int y, Color c) {
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), p);
    }

    // 猫以「基准位置 (11, 15)」为原点，按 catPos 平移
    final double ox = (catPos.dx - 11) * u;
    final double oy = (catPos.dy - 15) * u;
    canvas.save();
    canvas.translate(ox, oy);

    // 尾巴：独立部件，绕尾根旋转
    canvas.save();
    canvas.translate(16.5 * u, 13.0 * u);
    canvas.rotate(tailAngle);
    canvas.translate(-16.5 * u, -13.0 * u);
    px(17, 8, _CatColors.outline);
    px(18, 8, _CatColors.outline);
    px(17, 9, _CatColors.outline);
    px(18, 9, _CatColors.orange);
    px(18, 10, _CatColors.orange);
    px(17, 10, _CatColors.outline);
    px(17, 11, _CatColors.outline);
    px(18, 11, _CatColors.orange);
    px(17, 12, _CatColors.outline);
    px(16, 12, _CatColors.outline);
    canvas.restore();

    // 走动时腿交替
    final int legShift =
        walking ? (math.sin(walkPhase * math.pi * 6) > 0 ? 1 : 0) : 0;

    // 身体
    const List<List<int>> bodyRects = <List<int>>[
      <int>[7, 10, 9, 4],
      <int>[7, 14, 3, 3],
      <int>[13, 14, 3, 3],
      <int>[5, 13, 2, 2],
    ];
    for (final r in bodyRects) {
      for (int x = r[0]; x < r[0] + r[2]; x++) {
        for (int y = r[1]; y < r[1] + r[3]; y++) {
          px(x, y, _CatColors.cream);
        }
      }
    }
    for (int x = 6; x <= 16; x++) px(x, 16, _CatColors.outline);
    for (int y = 11; y <= 15; y++) px(6, y, _CatColors.outline);
    for (int y = 11; y <= 15; y++) px(16, y, _CatColors.outline);
    px(13, 11, _CatColors.orange);
    px(14, 11, _CatColors.orange);
    px(13, 12, _CatColors.orange);
    px(14, 12, _CatColors.brown);
    px(14, 13, _CatColors.orange);
    // 腿
    px(7 + legShift, 15, _CatColors.outline);
    px(13 - legShift, 15, _CatColors.outline);

    // 头
    for (int x = 7; x <= 16; x++) px(x, 3, _CatColors.outline);
    for (int x = 7; x <= 16; x++) px(x, 9, _CatColors.outline);
    for (int y = 4; y <= 8; y++) px(6, y, _CatColors.outline);
    for (int y = 4; y <= 8; y++) px(17, y, _CatColors.outline);
    for (int x = 7; x <= 16; x++) {
      for (int y = 4; y <= 8; y++) px(x, y, _CatColors.cream);
    }
    for (int x = 10; x <= 14; x++) px(x, 4, _CatColors.orange);
    for (int y = 4; y <= 6; y++) px(14, y, _CatColors.brown);
    px(8, 4, _CatColors.orange);
    // 耳朵
    for (int i = 0; i < 3; i++) {
      px(6 + i, 3 - i, _CatColors.outline);
      px(17 - i, 3 - i, _CatColors.outline);
    }
    for (int i = 0; i < 2; i++) {
      px(7 + i, 3 - i, _CatColors.pink);
      px(16 - i, 3 - i, _CatColors.pink);
    }
    // 眼睛
    if (eyesClosed) {
      for (int x = 8; x <= 10; x++) px(x, 6, _CatColors.outline);
      for (int x = 13; x <= 15; x++) px(x, 6, _CatColors.outline);
    } else {
      px(9, 5, _CatColors.eye);
      px(13, 5, _CatColors.eye);
      px(9, 6, _CatColors.eye);
      px(10, 6, _CatColors.eye);
      px(13, 6, _CatColors.eye);
      px(14, 6, _CatColors.eye);
    }
    // 鼻子和嘴
    px(11, 7, _CatColors.pink);
    px(12, 7, _CatColors.pink);
    px(11, 8, _CatColors.outline);
    px(12, 8, _CatColors.outline);
    if (happy) {
      px(10, 8, _CatColors.outline);
      px(13, 8, _CatColors.outline);
    }
    // 腮红
    px(7, 7, _CatColors.blush);
    px(16, 7, _CatColors.blush);

    // 点击 / 抚摸时飘起的像素爱心
    if (heart > 0 && heart < 1) {
      final double fy = -heart * 5.0;
      final Color hc =
          const Color(0xFFE2725B).withValues(alpha: 1 - heart);
      void hp(int x, int y) {
        p.color = hc;
        canvas.drawRect(Rect.fromLTWH(x * u, (y + fy) * u, u, u), p);
      }

      hp(10, -1);
      hp(12, -1);
      hp(9, 0);
      hp(10, 0);
      hp(11, 0);
      hp(12, 0);
      hp(13, 0);
      hp(9, 1);
      hp(10, 1);
      hp(11, 1);
      hp(12, 1);
      hp(13, 1);
      hp(10, 2);
      hp(11, 2);
      hp(12, 2);
      hp(11, 3);
    }

    // 睡觉时冒 Zzz
    if (sleeping) {
      final double zFloat = 0.7 * math.sin(ambient * math.pi * 4);
      final double zAlpha =
          0.55 + 0.35 * (0.5 + 0.5 * math.sin(ambient * math.pi * 4));
      final tp = TextPainter(
        text: TextSpan(
          text: 'z z Z',
          style: TextStyle(
            fontFamily: HavenColors.sans,
            fontSize: u * 1.7,
            color: HavenColors.inkFaint.withValues(alpha: zAlpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(15.0 * u, (1.5 + zFloat) * u));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PixelCatPainter oldDelegate) {
    return oldDelegate.eyesClosed != eyesClosed ||
        oldDelegate.tailAngle != tailAngle ||
        oldDelegate.happy != happy ||
        oldDelegate.sleeping != sleeping ||
        oldDelegate.walking != walking ||
        oldDelegate.walkPhase != walkPhase ||
        oldDelegate.catPos != catPos ||
        oldDelegate.fur != fur ||
        oldDelegate.ambient != ambient ||
        oldDelegate.heart != heart ||
        oldDelegate.stretch != stretch;
  }
}
