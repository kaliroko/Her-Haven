/// 像素猫 · 云养猫（整屏小房间）
///
/// 整个页面就是一间像素房间（墙、窗、门、床、地毯、书架、挂画、猫爬架…），
/// 猫在房间里自由走动。猫的 9 个姿势是从「猫。.jpg」九宫格裁出来的精灵帧
/// (assets/images/cat_*.png)，其余动作用 2D 部件变换实现：
/// 呼吸缩放、喂食弹跳、伸懒腰、走动翻转、爱心、Zzz、云飘、窗光、灰尘、毛球。
///
/// 状态：饱食 / 心情 / 整洁 / 掉毛 / 小鱼干 / 经验等级，全部只存本机。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/haven_widgets.dart';

/// 猫的调色板（三花：奶油 + 橘 + 棕 + 粉，轮廓深棕）
class _CatColors {
  static const Color cream = Color(0xFFF7EDD9);
  static const Color orange = Color(0xFFE8A45C);
  static const Color brown = Color(0xFF80604C);
  static const Color outline = Color(0xFF3D2B22);

  // 房间
  static const Color wall = Color(0xFFF7ECDD);
  static const Color wallStripe = Color(0xFFF1E2CE);
  static const Color skirting = Color(0xFFC9B199);
  static const Color floor = Color(0xFFDCC7AC);
  static const Color floorPlank = Color(0xFFCFB696);
  static const Color sky = Color(0xFFE8F2F7);
  static const Color frame = Color(0xFFB79B7C);
  static const Color rug = Color(0xFFC3D6C6);
  static const Color rugEdge = Color(0xFFAFC5B3);
  static const Color bedFrame = Color(0xFF8A6A4E);
  static const Color quilt = Color(0xFFE9C79A);
  static const Color pillow = Color(0xFFFFF6E6);
  static const Color door = Color(0xFFB79A79);
  static const Color doorKnob = Color(0xFFE8D08A);
  static const Color shelf = Color(0xFFA98A67);
  static const Color fur = Color(0x8F6B4A38);
}

class _CatState {
  double hunger = 78;
  double mood = 72;
  double clean = 88;
  double fur = 10; // 掉毛 / 地板脏乱 0~100
  int exp = 0;
  int fish = 12;
  int points = 0;              // 铲屎得到的积分
  Set<String> owned = <String>{}; // 商城已购买
  String name = '小满';          // 猫猫的名字（可改）
  String lastSign = '';         // 上次签到的日期 yyyy-m-d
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
        'points': points,
        'owned': owned.toList(),
        'name': name,
        'lastSign': lastSign,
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
    s.points = (m['points'] as num?)?.toInt() ?? 0;
    s.name = (m['name'] ?? '小满').toString().trim().isEmpty
        ? '小满'
        : (m['name'] ?? '小满').toString();
    s.lastSign = (m['lastSign'] ?? '').toString();
    final ow = m['owned'];
    if (ow is List) {
      s.owned = ow.map((e) => e.toString()).toSet();
    }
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

/// 房间的世界宽度（列）。屏幕只显示 36 列，可以左右滑动看完整房间。
const int _kWorldCols = 90;

/// 商城物品
class _ShopItem {
  const _ShopItem(this.id, this.name, this.cost, this.icon, this.desc);
  final String id;
  final String name;
  final int cost;
  final IconData icon;
  final String desc;
}

const List<_ShopItem> _kShopItems = <_ShopItem>[
  _ShopItem('scarf', '小围巾', 20, Icons.ac_unit_rounded, '给猫猫戴上暖暖的围巾'),
  _ShopItem('toy', '毛线球', 15, Icons.sports_baseball_rounded, '让房间里多一个可以玩的毛线球'),
  _ShopItem('lamp', '落地灯', 30, Icons.light_mode_rounded, '给房间添一盏暖黄色的灯'),
  _ShopItem('sofa', '小沙发', 40, Icons.chair_rounded, '房间里摆一张软软的小沙发'),
];

class HavenCatView extends StatefulWidget {
  const HavenCatView({super.key, this.onClose});

  /// 顶部「返回首页」按钮（猫猫页占满屏幕、dock 隐藏时用）
  final VoidCallback? onClose;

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

  /// 正在用手指拖猫（松手后就停在原地，不再弹回）
  bool _dragging = false;

  /// 这一次的手势是不是从猫身上开始的（点空白处=拖动房间）
  bool _dragCat = false;

  /// 房间横向滚动位置（屏幕像素）
  double _cameraX = 0;

  /// 左上角数值面板是否展开（点标题可折叠 / 展开）
  bool _statsOpen = true;

  /// 猫头顶的心情气泡文案（空串 = 不显示）
  String _bubble = '';
  Timer? _bubbleTimer;

  /// 待机时随机换一种坐姿（idle / sit / idle2）
  int _idleVariant = 0;
  Timer? _idleTimer;

  /// 地板上还没铲的猫屎（0~1 归一化位置）
  final List<Offset> _poops = <Offset>[];
  Timer? _poopTimer;

  /// 房间画布的实际尺寸（用于把手指位移换算成 0~1 归一化坐标）
  Size _sceneSize = const Size(1, 1);

  /// 互动反馈动画：feed / pet / bath / sweep（空串代表没有）
  String _reactKind = '';
  late final AnimationController _reactCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  /// 睡觉时趴的小窝（归一化位置）
  static const Offset _bedSpot = Offset(0.20, 0.76);
  Offset _posBeforeSleep = const Offset(0.52, 0.80);

  /// 猫在房间里的位置（0~1 归一化，按屏幕比例）
  Offset _catPos = const Offset(0.52, 0.80);
  Offset _catFrom = const Offset(0.52, 0.80);
  Offset _catTo = const Offset(0.52, 0.80);
  bool _roaming = false;

  /// 从「猫。.jpg」九宫格裁出来、量化好的 9 张像素猫精灵
  final Map<String, ui.Image> _sprites = <String, ui.Image>{};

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

  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  late final AnimationController _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  void _reactTo(String kind) {
    _reactKind = kind;
    _reactCtrl.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _reactKind = '');
    });
  }

  Timer? _blinkTimer;
  Timer? _roamTimer;
  Timer? _stretchTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSprite();
    _scheduleBlink();
    _roamTimer = Timer.periodic(const Duration(seconds: 4), (_) => _wander());
    _stretchTimer = Timer.periodic(const Duration(seconds: 11), (_) {
      if (!mounted || _sleeping || _roaming) return;
      _stretch.forward(from: 0);
    });
    _poopTimer = Timer.periodic(const Duration(seconds: 12), (_) => _maybePoop());
    _bubbleTimer =
        Timer.periodic(const Duration(seconds: 9), (_) => _updateBubble());
    _idleTimer =
        Timer.periodic(const Duration(seconds: 11), (_) => _nextIdleVariant());
  }

  /// 随机眨眼：2.4~6.2 秒一次，偶尔连眨两下，更自然
  void _scheduleBlink() {
    final int ms = 2400 + _rnd.nextInt(3800);
    _blinkTimer = Timer(Duration(milliseconds: ms), () async {
      if (!mounted) return;
      if (!_sleeping) {
        setState(() => _eyesClosed = true);
        await Future<void>.delayed(const Duration(milliseconds: 130));
        if (mounted) setState(() => _eyesClosed = false);
        // 偶尔再眨一下
        if (mounted && !_sleeping && _rnd.nextInt(5) == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 160));
          if (mounted && !_sleeping) {
            setState(() => _eyesClosed = true);
            await Future<void>.delayed(const Duration(milliseconds: 110));
            if (mounted) setState(() => _eyesClosed = false);
          }
        }
      }
      if (mounted) _scheduleBlink();
    });
  }

  /// 待机时偶尔换一下坐姿，别一直僵在一个姿势
  void _nextIdleVariant() {
    if (!mounted || _sleeping || _roaming) return;
    setState(() => _idleVariant = _rnd.nextInt(3));
  }

  /// 猫头顶的心情气泡（每 9 秒换一句，显示 2.6 秒后消失）
  void _updateBubble() {
    if (!mounted || _sleeping) return;
    String text;
    if (_cat.hunger < 30) {
      text = '有点饿了…';
    } else if (_cat.mood < 30) {
      text = '摸摸我嘛';
    } else if (_cat.fur > 60) {
      text = '地板上好多毛…';
    } else {
      const List<String> pool = <String>[
        '喵～', '今天也很喜欢你', '要一起玩吗', '呼噜呼噜',
        '尾巴好开心', '在等你回来', '再摸一下嘛',
      ];
      text = pool[_rnd.nextInt(pool.length)];
    }
    setState(() => _bubble = text);
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
      if (mounted && _bubble == text) setState(() => _bubble = '');
    });
  }

  /// 每日签到：每天一次，+5 积分 +1 小鱼干 +5 经验
  Future<void> _signIn() async {
    final DateTime n = DateTime.now();
    final String today = '${n.year}-${n.month}-${n.day}';
    if (_cat.lastSign == today) {
      showHavenToast(context, '今天已经签过啦，明天再来');
      return;
    }
    setState(() {
      _cat.lastSign = today;
      _cat.points += 5;
      _cat.fish += 1;
      _cat.exp += 5;
    });
    _heart.forward(from: 0);
    await _save();
    if (!mounted) return;
    showHavenToast(context, '签到成功：积分 +5，小鱼干 +1');
  }

  /// 给猫猫改名字
  Future<void> _rename() async {
    final TextEditingController ctrl =
        TextEditingController(text: _cat.name);
    final String? newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('给猫猫起个名字'),
        content: TextField(
          controller: ctrl,
          maxLength: 8,
          autofocus: true,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(ctx).pop(ctrl.text.trim().isEmpty ? null : ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName != null && newName.isNotEmpty && mounted) {
      setState(() => _cat.name = newName);
      await _save();
      if (mounted) showHavenToast(context, '以后就叫你 $newName 啦');
    }
  }

  /// 猫随机拉屎（最多 3 堆）
  void _maybePoop() {
    if (!mounted || _loading) return;
    if (_poops.length >= 3) return;
    if (_rnd.nextDouble() < 0.45) {
      final p = Offset(
        0.15 + _rnd.nextDouble() * 0.70,
        0.64 + _rnd.nextDouble() * 0.26,
      );
      setState(() => _poops.add(p));
    }
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _roamTimer?.cancel();
    _stretchTimer?.cancel();
    _poopTimer?.cancel();
    _bubbleTimer?.cancel();
    _idleTimer?.cancel();
    _ambient.dispose();
    _heart.dispose();
    _stretch.dispose();
    _breath.dispose();
    _jump.dispose();
    _tail.dispose();
    _roam.dispose();
    _reactCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSprite() async {
    const List<String> names = <String>[
      'idle', 'play', 'yawn', 'sleep', 'sit', 'run', 'happy', 'look', 'idle2',
    ];
    for (final n in names) {
      try {
        final data = await rootBundle.load('assets/images/cat_$n.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        if (!mounted) return;
        _sprites[n] = frame.image;
      } catch (_) {
        // 某张图片缺了也没关系
      }
    }
    if (mounted) setState(() {});
  }

  /// 按状态挑一张帧：睡 / 打哈欠 / 跑 / 被拖 / 开心 / 饿 / 默认坐姿
  ui.Image? _pickSprite() {
    if (_sleeping) return _sprites['sleep'] ?? _sprites['idle'];
    if (_reactKind.isNotEmpty && _reactCtrl.value < 1) {
      // 互动反馈：吃饭张嘴 / 被摸眯眼 / 洗澡 / 打扫时抬头看
      switch (_reactKind) {
        case 'feed':
          return _sprites['yawn'] ?? _sprites['idle'];
        case 'pet':
          return _sprites['happy'] ?? _sprites['idle'];
        case 'bath':
          return _sprites['play'] ?? _sprites['idle'];
        case 'sweep':
          return _sprites['look'] ?? _sprites['idle'];
        default:
          return _sprites['idle'];
      }
    }
    if (_stretch.value > 0.15 && _stretch.value < 0.98) {
      return _sprites['yawn'] ?? _sprites['idle'];
    }
    if (_roaming) return _sprites['run'] ?? _sprites['idle'];
    if (_dragging) return _sprites['play'] ?? _sprites['idle'];
    if (_cat.mood > 78) return _sprites['happy'] ?? _sprites['idle'];
    if (_cat.hunger < 30) return _sprites['look'] ?? _sprites['idle'];
    // 待机姿：在 idle / sit / idle2 之间随机
    const List<String> idlePool = <String>['idle', 'sit', 'idle2'];
    return _sprites[idlePool[_idleVariant % idlePool.length]] ??
        _sprites['idle'];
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

  void _wander() {
    if (!mounted || _loading || _sleeping || _roaming) return;
    if (_dragging) return;
    // 有时它就待着不动（更自然，不是永动机）
    if (_rnd.nextDouble() < 0.35) return;
    _goToRandomSpot();
  }

  void _goToRandomSpot() {
    // 整个大房间的地板范围：x 0.04~0.96，y 0.62~0.90
    final nx = 0.04 + _rnd.nextDouble() * 0.92;
    final ny = 0.62 + _rnd.nextDouble() * 0.28;
    final target = Offset(nx, ny);
    final dist = (target - _catPos).distance;
    // 距离越远，走得越久（世界宽了很多，按比例放长）
    _roam.duration =
        Duration(milliseconds: (700 + dist * 2600 * _kWorldCols / 36).round());
    setState(() {
      _catFrom = _catPos;
      _catTo = target;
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
        _cat.fur = (_cat.fur + 1.5).clamp(0, 100);
      });
      _ensureCatVisible();
      _save();
    });
  }

  /// 猫走出视野时，把镜头横向挪到能看见它
  void _ensureCatVisible() {
    final double u = _sceneSize.width / 36;
    final double worldW = _kWorldCols * u;
    final double maxCam = math.max(0.0, worldW - _sceneSize.width);
    if (maxCam <= 0) return;
    final double sx = _catPos.dx * worldW - _cameraX;
    if (sx < _sceneSize.width * 0.18 || sx > _sceneSize.width * 0.82) {
      setState(() {
        _cameraX =
            (_catPos.dx * worldW - _sceneSize.width * 0.5).clamp(0.0, maxCam);
      });
    }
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
    _reactTo('feed');
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '吃掉一条小鱼干，饱食 +22');
  }

  void _heartPop() {
    if (_sleeping) _wakeByTouch();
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
    _reactTo('pet');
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
    _reactTo('bath');
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '洗得香香的，整洁 +35');
  }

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
    _reactTo('sweep');
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '把地板的猫毛扫干净了，掉毛 -35');
  }

  /// 铲屎：每一堆 +2 积分
  Future<void> _scoop() async {
    if (_poops.isEmpty) {
      showHavenToast(context, '地板上很干净，暂时没有要铲的');
      return;
    }
    final int n = _poops.length;
    setState(() {
      _poops.clear();
      _cat.points += n * 2;
      _cat.exp += 2;
      _cat.last = DateTime.now();
    });
    _reactTo('sweep');
    _bounce();
    await _save();
    if (!mounted) return;
    showHavenToast(context, '铲屎 $n 次，积分 +${n * 2}');
  }

  /// 打开积分商城
  void _openShop() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HavenColors.bgSoft,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('积分商城', style: HavenColors.viewTitle),
                    const Spacer(),
                    Text('积分 ${_cat.points}', style: HavenColors.cardTitle),
                  ],
                ),
                const SizedBox(height: HavenSpace.sm),
                for (final it in _kShopItems) _shopRow(it, setSheet),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shopRow(_ShopItem it, StateSetter setSheet) {
    final bool has = _cat.owned.contains(it.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Icon(it.icon, size: 20, color: HavenColors.rose),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(it.name, style: HavenColors.cardTitle),
                Text(it.desc, style: HavenColors.small),
              ],
            ),
          ),
          if (has)
            Text('已拥有', style: HavenColors.small)
          else
            HavenButton(
              label: '${it.cost} 积分',
              height: 34,
              onPressed: () async {
                if (_cat.points < it.cost) {
                  showHavenToast(context, '积分不够，去铲屎攒一攒吧');
                  return;
                }
                setState(() {
                  _cat.points -= it.cost;
                  _cat.owned.add(it.id);
                });
                setSheet(() {});
                await _save();
                if (mounted) showHavenToast(context, '买到了 ${it.name}');
              },
            ),
        ],
      ),
    );
  }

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

  void _wakeByTouch() {
    setState(() {
      _sleeping = false;
      // 从窝里回到之前站的位置（之前漏了这一步，醒了还留在窝里）
      _catPos = _posBeforeSleep;
      _breath.repeat(reverse: true);
      _tail.repeat(reverse: true);
    });
    showHavenToast(context, '被吵醒啦，它伸了个懒腰');
  }

  Future<void> _toggleSleep() async {
    setState(() {
      _sleeping = !_sleeping;
      if (_sleeping) {
        _cat.mood = (_cat.mood + 6).clamp(0, 100);
        _posBeforeSleep = _catPos;
        _catPos = _bedSpot;
        _breath.stop();
        _tail.stop();
      } else {
        _catPos = _posBeforeSleep;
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
    if (_loading) {
      return const Center(child: HavenPulse());
    }
    _sceneSize = MediaQuery.sizeOf(context);

    return Stack(
      children: <Widget>[
        // 整个页面就是房间
        Positioned.fill(
          child: DragTarget<String>(
            onWillAcceptWithDetails: (_) => _cat.fish > 0,
            onAcceptWithDetails: (_) => _feed(),
            builder: (context, candidate, rejected) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _heartPop,
                onPanStart: (d) {
                  final Size sz = _sceneSize;
                  final double u = sz.width / 36;
                  final double worldW = _kWorldCols * u;
                  final int rows = math.max(20, (sz.height / u).ceil());
                  final double sw = 10 * u;
                  final double sh = sw * 1.27;
                  final double cxS = _catPos.dx * worldW - _cameraX;
                  final double cyS = _catPos.dy * rows * u;
                  final Rect catRect = Rect.fromLTWH(
                      cxS - sw / 2, cyS - sh, sw, sh).inflate(u * 1.5);
                  // 手指按在猫身上 → 拖猫；否则 → 拖房间（横向滚动）
                  _dragCat = catRect.contains(d.localPosition);
                  if (_dragCat) {
                    setState(() => _dragging = true);
                    if (_sleeping) _wakeByTouch();
                    if (_roaming) {
                      _roam.stop();
                      _catPos = _catTo;
                      _roaming = false;
                    }
                  }
                },
                onPanUpdate: (d) {
                  final Size sz = _sceneSize;
                  final double worldW = _kWorldCols * (sz.width / 36);
                  final double maxCam = math.max(0.0, worldW - sz.width);
                  setState(() {
                    if (_dragCat) {
                      // 手指拖到哪，猫就固定在哪
                      _catPos = Offset(
                        (_catPos.dx + d.delta.dx / worldW).clamp(0.02, 0.98),
                        (_catPos.dy + d.delta.dy / sz.height)
                            .clamp(0.50, 0.95),
                      );
                    } else {
                      // 左右滑动房间
                      _cameraX = (_cameraX - d.delta.dx).clamp(0.0, maxCam);
                    }
                  });
                },
                onPanEnd: (_) => setState(() {
                  _dragging = false;
                  _dragCat = false;
                }),
                child: AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[
                    _breath,
                    _jump,
                    _tail,
                    _roam,
                    _ambient,
                    _heart,
                    _stretch,
                    _reactCtrl
                  ]),
                  builder: (context, _) {
                    final b = _breath.value;
                    final t = _jump.value;
                    final jumpY = -10.0 * math.sin(math.pi * t);
                    final walkT =
                        Curves.easeInOut.transform(_roam.value);
                    final pos = _roaming
                        ? Offset.lerp(_catFrom, _catTo, walkT)!
                        : _catPos;
                    final facingLeft =
                        _roaming && (_catTo.dx < _catFrom.dx);
                    final stretchV = math.sin(math.pi * _stretch.value);

                    return SizedBox.expand(
                      child: CustomPaint(
                        painter: _RoomPainter(
                          catPos: pos,
                          sprite: _pickSprite(),
                          eyesClosed:
                              _sleeping || _eyesClosed || _cat.isSleepy,
                          sleeping: _sleeping,
                          happy: _cat.mood > 70 && !_sleeping,
                          ambient: _ambient.value,
                          heart: _heart.value,
                          fur: _cat.fur,
                          walking: _roaming,
                          walkPhase: walkT,
                          breath: b,
                          jumpY: jumpY,
                          facingLeft: facingLeft,
                          stretchV: stretchV,
                          reactKind: _reactKind,
                          reactT: _reactCtrl.value,
                          poops: _poops,
                          owned: _cat.owned,
                          bubble: _bubble,
                          cameraX: _cameraX,
                          dragging: _dragging,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),

        // 左上角：各项数值（饱食 / 心情 / 整洁 / 掉毛）
        Positioned(
          left: HavenSpace.page,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _buildStatsPanel(),
            ),
          ),
        ),

        // 顶部居中：返回首页（猫猫页没有底部 dock）
        if (widget.onClose != null)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Center(
                  child: GestureDetector(
                    onTap: widget.onClose,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: HavenColors.glassOpaque,
                        borderRadius:
                            BorderRadius.circular(HavenColors.radiusPill),
                        border: Border.all(color: HavenColors.glassBorder),
                      ),
                      child: Text('‹ 首页',
                          style: HavenColors.small.copyWith(fontSize: 11)),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 右上角：等级 + 小鱼干（可拖去喂猫）
        Positioned(
          right: HavenSpace.page,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _buildFishChip(),
            ),
          ),
        ),

        // 最底部：全部动作按钮
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  HavenSpace.page, 0, HavenSpace.page, 8),
              child: _buildActionBar(),
            ),
          ),
        ),
      ],
    );
  }

  /// 左上角：数值面板（紧凑版）
  Widget _buildStatsPanel() {
    return SizedBox(
      width: 132,
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _rename,
                    child: Text(
                      '${_cat.name} · Lv.${_cat.level}',
                      style: HavenColors.small.copyWith(fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _statsOpen = !_statsOpen),
                  child: Icon(
                    _statsOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: HavenColors.inkFaint,
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: _statsOpen
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const SizedBox(height: 4),
                        _bar('饱食', _cat.hunger),
                        const SizedBox(height: 3),
                        _bar('心情', _cat.mood),
                        const SizedBox(height: 3),
                        _bar('整洁', _cat.clean),
                        const SizedBox(height: 3),
                        _bar('掉毛', _cat.fur),
                        if (_cat.messy)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text('毛有点多了，扫一扫吧',
                                style:
                                    HavenColors.small.copyWith(fontSize: 10)),
                          ),
                      ],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  /// 右上角：等级称号 + 小鱼干
  Widget _buildFishChip() {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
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
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.set_meal_rounded,
                    size: 16, color: HavenColors.rose),
                const SizedBox(width: 4),
                Text('${_cat.fish}', style: HavenColors.cardTitle),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('积分 ${_cat.points}',
              style: HavenColors.small.copyWith(fontSize: 11)),
        ],
      ),
    );
  }

  /// 最底部：一横排可左右滑动的动作按钮（只占一行高）
  Widget _buildActionBar() {
    final List<Widget> items = <Widget>[
      HavenButton(label: '喂小鱼干', height: 38, onPressed: _feed),
      const SizedBox(width: 8),
      HavenButton(
          label: '摸摸',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _pet),
      const SizedBox(width: 8),
      HavenButton(
          label: '洗澡',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _bath),
      const SizedBox(width: 8),
      HavenButton(
          label: '逗猫',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _play),
      const SizedBox(width: 8),
      HavenButton(
          label: _sleeping ? '叫醒' : '睡觉',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _toggleSleep),
      const SizedBox(width: 8),
      HavenButton(
          label: '打扫',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _sweep),
      const SizedBox(width: 8),
      HavenButton(
          label: _poops.isEmpty ? '铲屎' : '铲屎 ×${_poops.length}',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _scoop),
      const SizedBox(width: 8),
      HavenButton(
          label: '商城',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _openShop),
      const SizedBox(width: 8),
      HavenButton(
          label: '签到',
          type: HavenButtonType.ghost,
          height: 38,
          onPressed: _signIn),
    ];

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        physics: const BouncingScrollPhysics(),
        children: items,
      ),
    );
  }

  Widget _bar(String label, double value) {
    return Row(
      children: <Widget>[
        SizedBox(
            width: 22,
            child: Text(label, style: HavenColors.small.copyWith(fontSize: 10))),
        const SizedBox(width: 4),
        Expanded(child: HavenBar(value: value / 100, height: 5)),
        const SizedBox(width: 4),
        SizedBox(
          width: 20,
          child: Text('${value.round()}',
              textAlign: TextAlign.right,
              style: HavenColors.small.copyWith(fontSize: 10)),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// 整屏房间 + 像素猫
// ══════════════════════════════════════════════════════════════════

class _RoomPainter extends CustomPainter {
  const _RoomPainter({
    required this.catPos,
    required this.sprite,
    required this.eyesClosed,
    required this.sleeping,
    required this.happy,
    required this.ambient,
    required this.heart,
    required this.fur,
    required this.walking,
    required this.walkPhase,
    required this.breath,
    required this.jumpY,
    required this.facingLeft,
    required this.stretchV,
    required this.reactKind,
    required this.reactT,
    required this.poops,
    required this.owned,
    required this.bubble,
    required this.cameraX,
    required this.dragging,
  });

  /// 0~1 归一化位置
  final Offset catPos;
  final ui.Image? sprite;
  final bool eyesClosed;
  final bool sleeping;
  final bool happy;
  final double ambient;
  final double heart;
  final double fur;
  final bool walking;
  final double walkPhase;

  final double breath;
  final double jumpY;
  final bool facingLeft;
  final double stretchV;
  final String reactKind;
  final double reactT;
  final List<Offset> poops;
  final Set<String> owned;
  final String bubble;
  final double cameraX;
  final bool dragging;

  @override
  void paint(Canvas canvas, Size size) {
    // 房间宽 90 列像素，屏幕只显示 36 列宽；行数按屏幕高度
    const int cols = _kWorldCols;
    final double u = size.width / 36;
    final int rows = math.max(20, (size.height / u).ceil());
    final int floorY = (rows * 0.56).round();

    final Paint p = Paint();

    void cell(int x, int y, Color c) {
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), p);
    }

    void box(int x, int y, int w, int h, Color c) {
      p.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, w * u, h * u), p);
    }

    // 镜头平移：之后画的都是房间里的世界坐标
    canvas.save();
    canvas.translate(-cameraX, 0);

    // ── 墙 + 壁纸竖条 ─────────────────────────────────────────
    box(0, 0, cols, floorY, _CatColors.wall);
    for (int x = 0; x < cols; x += 3) {
      box(x, 0, 1, floorY, _CatColors.wallStripe);
    }
    // 踢脚线
    box(0, floorY - 1, cols, 1, _CatColors.skirting);

    // ── 地板（木板横纹）────────────────────────────────────────
    box(0, floorY, cols, rows - floorY, _CatColors.floor);
    for (int y = floorY + 2; y < rows; y += 3) {
      box(0, y, cols, 1, _CatColors.floorPlank);
    }
    for (int x = 4; x < cols; x += 8) {
      box(x, floorY, 1, 3, _CatColors.floorPlank);
    }

    // ── 窗（右侧墙上）+ 窗外天光 + 飘动的云 ──────────────────
    final int winX = cols - 15;
    final int winY = 3;
    final int winW = 12;
    final int winH = 11;
    box(winX - 1, winY - 1, winW + 2, winH + 2, _CatColors.frame);
    box(winX, winY, winW, winH, _CatColors.sky);
    // 天空分层：上淡蓝、下暖黄
    box(winX, winY, winW, 2, const Color(0xFFE1EDF4));
    box(winX, winY + winH - 3, winW, 3, const Color(0xFFF6EAD8));
    // 太阳（慢慢呼吸）
    box(winX + 8, winY + 2, 2, 2, const Color(0xFFFFE6A3));
    // 十字窗棂
    box(winX + winW ~/ 2, winY, 1, winH, _CatColors.frame);
    box(winX, winY + winH ~/ 2, winW, 1, _CatColors.frame);
    // 两层云（速度不同，更有纵深）
    final int cloudX =
        winX + 1 + ((math.sin(ambient * math.pi * 2) * 0.5 + 0.5) * (winW - 4)).round();
    box(cloudX, winY + 2, 3, 1, const Color(0xFFFFFFFF));
    box(cloudX + 1, winY + 1, 2, 1, const Color(0xFFFFFFFF));
    final int cloudX2 =
        winX + 1 + ((math.sin(ambient * math.pi * 2 + 2.1) * 0.5 + 0.5) * (winW - 5)).round();
    box(cloudX2, winY + 5, 2, 1, const Color(0xCCFFFFFF));
    // 窗帘（两侧，轻轻摆）
    final int curt = (math.sin(ambient * math.pi * 2) * 0.6).round();
    box(winX - 2, winY, 1 + (curt > 0 ? 1 : 0), winH + 3, _CatColors.quilt);
    box(winX + winW + 1, winY, 1 + (curt < 0 ? 1 : 0), winH + 3, _CatColors.quilt);
    // 窗帘杆
    box(winX - 3, winY - 1, winW + 6, 1, _CatColors.frame);
    // 窗台
    box(winX - 2, winY + winH + 1, winW + 4, 1, _CatColors.frame);
    // 窗台角落的小盆栽（叶子轻摆）
    final int leaf = (math.sin(ambient * math.pi * 2 + 0.7) * 0.8).round();
    box(winX - 1, winY + winH, 3, 1, _CatColors.bedFrame); // 花盆
    box(winX + leaf, winY + winH - 2, 1, 2, const Color(0xFF7FA36A));
    box(winX + 1 - leaf, winY + winH - 3, 1, 2, const Color(0xFF9CBF86));

    // ── 挂钟（画右侧）───────────────────────────────────────────
    box(15, 2, 7, 7, _CatColors.frame);
    box(16, 3, 5, 5, const Color(0xFFFBF5E8));
    // 钟摆指针（秒针随 ambient 转）
    final double ang = ambient * math.pi * 2 * 3;
    p.color = _CatColors.outline;
    final double pivX = 18.5 * u;
    final double pivY = 5.5 * u;
    canvas.drawLine(
      Offset(pivX, pivY),
      Offset(pivX + math.cos(ang) * 2.0 * u, pivY + math.sin(ang) * 2.0 * u),
      Paint()
        ..color = _CatColors.outline
        ..strokeWidth = math.max(1, u * 0.28),
    );
    canvas.drawRect(
        Rect.fromLTWH(18.0 * u, 5.0 * u, u, u), Paint()..color = _CatColors.outline);

    // ── 窗外飞过的小鸟 ──────────────────────────────────────────
    final double birdT = (ambient * 2) % 1.0;
    if (birdT < 0.6) {
      final int bx0 = winX + 1 + (birdT / 0.6 * (winW - 3)).round();
      final int by0 = winY + 4;
      box(bx0, by0, 1, 1, _CatColors.outline);
      box(bx0 + 1, by0 - 1, 1, 1, _CatColors.outline);
      box(bx0 + 2, by0, 1, 1, _CatColors.outline);
    }

    // ── 挂画（左墙）────────────────────────────────────────────
    box(2, 3, 10, 9, _CatColors.frame);
    box(3, 4, 8, 7, const Color(0xFFF3E3CB));
    // 画里的小房子
    box(5, 8, 4, 3, _CatColors.quilt);
    box(5, 7, 4, 1, _CatColors.outline);

    // ── 门（最右侧墙上）───────────────────────────────────────
    final int doorW = 7;
    final int doorH = math.min(22, floorY - 4);
    final int doorX = cols - doorW - 1;
    final int doorY = floorY - doorH;
    box(doorX, doorY, doorW, doorH, _CatColors.door);
    box(doorX + 1, doorY + 1, doorW - 2, doorH - 2, const Color(0xFFC2A582));
    box(doorX + doorW - 2, doorY + doorH ~/ 2, 1, 1, _CatColors.doorKnob);

    // ── 书架（贴在门左边）─────────────────────────────────────
    final int shelfX = doorX - 10;
    final int shelfY = floorY - 16;
    box(shelfX, shelfY, 9, 16, _CatColors.shelf);
    for (int r = 0; r < 3; r++) {
      final int sy = shelfY + 2 + r * 5;
      box(shelfX + 1, sy, 7, 3, const Color(0xFFE8D8BE));
      for (int b = 0; b < 8; b += 2) {
        box(shelfX + 1 + b, sy, 1, 3,
            b % 4 == 0 ? _CatColors.orange : _CatColors.brown);
      }
    }

    // ── 床（左下）───────────────────────────────────────────────
    final int bedX = 2;
    final int bedW = 15;
    final int bedH = 8;
    final int bedY = floorY + 3;
    box(bedX, bedY, bedW, bedH, _CatColors.quilt);
    box(bedX, bedY + bedH - 1, bedW, 1, _CatColors.bedFrame);
    box(bedX, bedY + bedH, bedW, 1, _CatColors.bedFrame);
    // 枕头
    box(bedX + 1, bedY, 4, 3, _CatColors.pillow);
    // 被子折边
    box(bedX + 6, bedY, 9, 1, _CatColors.pillow);

    // ── 地毯（中间）─────────────────────────────────────────────
    final int rugX = 13;
    final int rugY = floorY + 20;
    final int rugW = 18;
    final int rugH = 9;
    box(rugX, rugY, rugW, rugH, _CatColors.rugEdge);
    box(rugX + 1, rugY + 1, rugW - 2, rugH - 2, _CatColors.rug);
    for (int x = rugX + 3; x < rugX + rugW - 2; x += 4) {
      box(x, rugY + 4, 2, 1, _CatColors.rugEdge);
    }

    // ── 猫爬架（右中）───────────────────────────────────────────
    final int treeX = cols - 9;
    final int treeY = floorY + 6;
    box(treeX + 3, treeY, 1, 8, _CatColors.shelf);
    box(treeX, treeY + 8, 7, 1, _CatColors.shelf);
    box(treeX + 1, treeY - 2, 5, 2, _CatColors.quilt);
    box(treeX + 2, treeY - 4, 3, 2, _CatColors.cream);
    // 吊着的逗猫小球（左右轻摆）
    final int dangle = (math.sin(ambient * math.pi * 4) * 1.6).round();
    box(treeX + 3 + dangle, treeY - 3, 1, 1, _CatColors.outline); // 细线
    box(treeX + 3 + dangle, treeY - 2, 2, 2, _CatColors.orange);  // 小球

    // ── 窗光落在地板上，慢慢呼吸 ───────────────────────────────
    final double light =
        0.05 + 0.05 * (0.5 + 0.5 * math.sin(ambient * math.pi * 2));
    p.color = Colors.white.withValues(alpha: light);
    canvas.drawRect(
      Rect.fromLTWH(winX * u, floorY * u, winW * u, (rows - floorY) * u),
      p,
    );

    // ── 浮尘 ────────────────────────────────────────────────────
    for (int i = 0; i < 7; i++) {
      final double ph = (ambient + i * 0.17) % 1.0;
      final double dx =
          2.0 + i * 4.6 + math.sin((ambient + i) * math.pi * 2) * 1.4;
      final double dy = 2.0 + ph * (rows * 0.6);
      p.color = const Color(0xFFFFFFFF).withValues(alpha: 0.5 * (1 - ph));
      canvas.drawRect(Rect.fromLTWH(dx * u, dy * u, u * 0.6, u * 0.6), p);
    }

    // ── 地板上的猫毛 ────────────────────────────────────────────
    if (fur > 1) {
      final n = (fur / 100 * 60).round().clamp(0, 60);
      final rnd = math.Random(7);
      for (int i = 0; i < n; i++) {
        final fx = rnd.nextInt(cols);
        final fy = floorY + 1 + rnd.nextInt(rows - floorY - 1);
        cell(fx, fy, _CatColors.fur);
      }
    }

    // ── 小毛球滚来滚去 ──────────────────────────────────────────
    final double ballX = 0.5 + 0.15 * math.sin(ambient * math.pi * 4);
    final int bx = (ballX * cols).round();
    final int by = floorY + 24;
    box(bx, by, 2, 2, _CatColors.orange);
    box(bx, by + 2, 2, 1, _CatColors.brown);

    // ── 猫屎：没铲掉就留在地板上 ────────────────────────────────
    for (final pp in poops) {
      final double px0 = pp.dx * cols * u;
      final double py0 = pp.dy * rows * u;
      p.color = const Color(0xFF6B4A32);
      canvas.drawRect(
          Rect.fromLTWH(px0 - 1.2 * u, py0 - 1.4 * u, 2.4 * u, 1.5 * u), p);
      p.color = const Color(0xFF8A6444);
      canvas.drawRect(
          Rect.fromLTWH(px0 - 0.7 * u, py0 - 2.0 * u, 1.3 * u, 0.8 * u), p);
      p.color = const Color(0xFF573A26);
      canvas.drawRect(
          Rect.fromLTWH(px0 - 0.2 * u, py0 - 2.4 * u, 0.4 * u, 0.6 * u), p);
    }

    // ── 商城买到的东西 ────────────────────────────────────────
    if (owned.contains('lamp')) {
      final int lx = 4;
      final int ly = floorY - 1;
      box(lx, ly - 12, 1, 12, _CatColors.bedFrame);
      box(lx - 1, ly - 14, 3, 3, const Color(0xFFFFE9A8));
      box(lx - 2, ly - 13, 1, 1, const Color(0xFFFFD27F));
      box(lx - 1, ly, 3, 1, _CatColors.bedFrame);
    }
    if (owned.contains('sofa')) {
      final int sx = cols - 22;
      final int sy = floorY + 4;
      box(sx, sy, 14, 4, const Color(0xFFD8B48C));      // 靠背
      box(sx, sy + 4, 14, 2, const Color(0xFFE3C39E));  // 坐垫
      box(sx, sy + 6, 2, 2, _CatColors.bedFrame);
      box(sx + 12, sy + 6, 2, 2, _CatColors.bedFrame);
    }
    if (owned.contains('toy')) {
      // 彩色毛线球
      final int tx = (0.72 * cols).round();
      final int ty = floorY + 18;
      box(tx, ty, 3, 3, const Color(0xFFB9C6E8));
      box(tx + 1, ty + 1, 1, 1, const Color(0xFF8EA0D8));
    }

    // ── 猫窝（睡觉趴在里面）─────────────────────────────────────
    final double nestCX = 0.20 * cols * u;
    final double nestCY = 0.76 * rows * u;
    p.color = _CatColors.bedFrame;
    canvas.drawOval(
        Rect.fromLTWH(nestCX - 5.5 * u, nestCY - 2.2 * u, 11 * u, 4.8 * u), p);
    p.color = _CatColors.quilt;
    canvas.drawOval(
        Rect.fromLTWH(nestCX - 4.6 * u, nestCY - 1.4 * u, 9.2 * u, 3.2 * u), p);

    // ── 猫 ─────────────────────────────────────────────────────
    final double cx = catPos.dx * cols * u;
    final double cy = catPos.dy * rows * u + jumpY;
    final double sw = 10.0 * u; // 猫宽约 10 格（原 12 略大）
    final double sh = sprite == null
        ? sw * 1.3
        : sw * sprite!.height / sprite!.width;
    final Rect dst = Rect.fromLTWH(-sw / 2, -sh, sw, sh);

    canvas.save();
    canvas.translate(cx, cy);
    if (facingLeft) canvas.scale(-1, 1);

    // 一步一步踏步：迈步时身体轻抬 + 微微前倾 + 左右轻摆
    if (walking) {
      final double ph = walkPhase * math.pi * 8; // 每 1.4 秒约 4 步
      final double step = math.sin(ph);
      canvas.translate(step * u * 0.35, -step.abs() * u * 0.9);
      canvas.rotate(step * 0.035);
      // 踩地压扁、抬脚拉长
      final double squash = step.abs();
      canvas.scale(1 + 0.035 * squash, 1 - 0.05 * squash);
    }

    // 互动反馈
    if (reactT > 0 && reactT < 1 && reactKind.isNotEmpty) {
      final r = math.sin(math.pi * reactT);
      switch (reactKind) {
        case 'feed':
          canvas.translate(0, -r * u * 1.2);
          break;
        case 'pet':
          canvas.rotate(math.sin(reactT * math.pi * 6) * 0.05);
          break;
        case 'bath':
          canvas.scale(1 + 0.05 * math.sin(reactT * math.pi * 8), 1);
          break;
        case 'sweep':
          canvas.translate(0, -r * u * 0.5);
          break;
      }
    }

    // 待机时轻轻晃一下（更有活气）
    if (!walking && !sleeping) {
      canvas.rotate(math.sin(ambient * math.pi * 2) * 0.008);
      canvas.translate(math.sin(ambient * math.pi * 2) * u * 0.2, 0);
    }
    // 睡觉时极轻的翻身
    if (sleeping) {
      canvas.rotate(math.sin(ambient * math.pi * 2) * 0.012);
    }
    // 被拖起来的时候晃一晃
    if (dragging) {
      canvas.rotate(math.sin(ambient * math.pi * 8) * 0.04);
    }

    // 呼吸 + 伸懒腰（睡觉时改成缓慢的呼吸）
    final double sleepBreath =
        sleeping ? 0.014 * math.sin(ambient * math.pi * 4) : 0.0;
    canvas.scale(
      (1 - 0.012 * breath) * (1 - 0.02 * stretchV),
      1 + 0.018 * breath + 0.06 * stretchV + sleepBreath,
    );

    // 影子
    p.color = const Color(0x22000000);
    canvas.drawOval(
      Rect.fromLTWH(-sw * 0.42, -sh * 0.04, sw * 0.84, sh * 0.10),
      p,
    );

    if (sprite != null) {
      canvas.drawImageRect(
        sprite!,
        Rect.fromLTWH(0, 0, sprite!.width.toDouble(), sprite!.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.none,
      );
      if (eyesClosed) {
        // 闭眼：按精灵图里的眼睛位置盖两条（左 0.18~0.29、右 0.56~0.66）
        p.color = _CatColors.outline;
        canvas.drawRect(
            Rect.fromLTWH(dst.left + sw * 0.18, dst.top + sh * 0.31,
                sw * 0.11, sh * 0.028),
            p);
        canvas.drawRect(
            Rect.fromLTWH(dst.left + sw * 0.56, dst.top + sh * 0.31,
                sw * 0.11, sh * 0.028),
            p);
      } else if (!sleeping) {
        // 睁眼：在两只眼睛上点一点高光，眼睛更有神
        p.color = const Color(0xFFFFFFFF).withValues(alpha: 0.85);
        canvas.drawRect(
            Rect.fromLTWH(dst.left + sw * 0.20, dst.top + sh * 0.315,
                sw * 0.035, sh * 0.022),
            p);
        canvas.drawRect(
            Rect.fromLTWH(dst.left + sw * 0.58, dst.top + sh * 0.315,
                sw * 0.035, sh * 0.022),
            p);
      }
    } else {
      // 精灵还没解码好时的占位
      p.color = _CatColors.cream;
      canvas.drawRect(dst, p);
    }

    // 商城买的围巾：绕在猫脖子上
    if (owned.contains('scarf')) {
      p.color = const Color(0xFFD9764F);
      canvas.drawRect(
          Rect.fromLTWH(dst.left + sw * 0.18, dst.top + sh * 0.60,
              sw * 0.70, sh * 0.06),
          p);
      canvas.drawRect(
          Rect.fromLTWH(dst.left + sw * 0.62, dst.top + sh * 0.60,
              sw * 0.14, sh * 0.20),
          p);
    }

    // ── 互动粒子 ────────────────────────────────────────────────
    if (reactT > 0 && reactT < 1) {
      final double r = reactT;
      if (reactKind == 'feed') {
        // 一条小鱼干从上方落进嘴里
        final double fy = -sh - 3.0 * u + r * 2.6 * u;
        p.color = _CatColors.orange;
        canvas.drawRect(
            Rect.fromLTWH(-1.6 * u, fy, 1.8 * u, 0.8 * u), p);
        canvas.drawRect(
            Rect.fromLTWH(0.2 * u, fy - 0.4 * u, 0.8 * u, 1.6 * u), p);
      } else if (reactKind == 'bath') {
        // 洗澡冒泡泡
        for (int i = 0; i < 6; i++) {
          final double phi = r * 1.8 + i * 0.6;
          final double bx2 = math.sin(phi) * 4.0 * u;
          final double by2 = -sh * 0.55 - r * 3.5 * u - i * 0.7 * u;
          p.color = const Color(0xFFFFFFFF).withValues(alpha: 0.15 + 0.5 * r);
          canvas.drawRect(Rect.fromLTWH(bx2, by2, u * 0.9, u * 0.9), p);
        }
      } else if (reactKind == 'sweep') {
        // 扫帚从左扫到右
        final double sx = -6.0 * u + r * 13.0 * u;
        p.color = _CatColors.brown;
        canvas.drawRect(Rect.fromLTWH(sx, -1.4 * u, 0.8 * u, 3.6 * u), p);
        p.color = _CatColors.quilt;
        canvas.drawRect(Rect.fromLTWH(sx - 0.6 * u, 1.9 * u, 2.2 * u, 1.0 * u), p);
      }
    }

    // ── 爱心 ────────────────────────────────────────────────────
    if (heart > 0 && heart < 1) {
      final double fy = -heart * sh * 0.7;
      final Color hc = const Color(0xFFE2725B).withValues(alpha: 1 - heart);
      p.color = hc;
      void hp(double x, double y) {
        canvas.drawRect(Rect.fromLTWH(x * u, -sh + fy + y * u, u, u), p);
      }

      hp(-1, -1);
      hp(1, -1);
      hp(-2, 0);
      hp(-1, 0);
      hp(0, 0);
      hp(1, 0);
      hp(2, 0);
      hp(-2, 1);
      hp(-1, 1);
      hp(0, 1);
      hp(1, 1);
      hp(2, 1);
      hp(-1, 2);
      hp(0, 2);
      hp(1, 2);
      hp(0, 3);
    }

    // ── 睡觉 Zzz ────────────────────────────────────────────────
    if (sleeping) {
      final double zFloat = 0.5 * math.sin(ambient * math.pi * 4);
      final tp = TextPainter(
        text: TextSpan(
          text: 'z z Z',
          style: TextStyle(
            fontFamily: HavenColors.sans,
            fontSize: u * 2.2,
            color: HavenColors.inkFaint.withValues(
                alpha: 0.55 +
                    0.35 * (0.5 + 0.5 * math.sin(ambient * math.pi * 4))),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(sw * 0.35, -sh - u * 1.5 + zFloat * u));
    }

    canvas.restore(); // 猫的变换
    canvas.restore(); // 相机平移

    // 猫头顶的心情气泡
    if (bubble.isNotEmpty) {
      final double scx = cx - cameraX;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: bubble,
          style: TextStyle(
            fontFamily: HavenColors.sans,
            fontSize: u * 1.9,
            color: HavenColors.inkStrong,
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double bw = tp.width + u * 2.0;
      final double bh = tp.height + u * 1.1;
      final double bx0 = (scx - bw / 2).clamp(4.0, size.width - bw - 4.0);
      final double by0 = (cy - sh - bh - u * 0.8).clamp(4.0, size.height);
      final RRect rr = RRect.fromRectAndRadius(
          Rect.fromLTWH(bx0, by0, bw, bh), Radius.circular(u * 1.4));
      p.color = HavenColors.glassOpaque;
      canvas.drawRRect(rr, p);
      p.color = HavenColors.glassBorder;
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      // 小尾巴
      p.color = HavenColors.glassOpaque;
      final Path tri = Path()
        ..moveTo(scx - u * 0.8, by0 + bh)
        ..lineTo(scx + u * 0.8, by0 + bh)
        ..lineTo(scx, by0 + bh + u * 0.7)
        ..close();
      canvas.drawPath(tri, p);
      tp.paint(canvas, Offset(bx0 + u * 1.0, by0 + u * 0.55));
    }
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) {
    return oldDelegate.catPos != catPos ||
        oldDelegate.sprite != sprite ||
        oldDelegate.eyesClosed != eyesClosed ||
        oldDelegate.sleeping != sleeping ||
        oldDelegate.happy != happy ||
        oldDelegate.ambient != ambient ||
        oldDelegate.heart != heart ||
        oldDelegate.fur != fur ||
        oldDelegate.walking != walking ||
        oldDelegate.walkPhase != walkPhase ||
        oldDelegate.breath != breath ||
        oldDelegate.jumpY != jumpY ||
        oldDelegate.facingLeft != facingLeft ||
        oldDelegate.stretchV != stretchV ||
        oldDelegate.reactKind != reactKind ||
        oldDelegate.reactT != reactT ||
        oldDelegate.poops.length != poops.length ||
        oldDelegate.owned.length != owned.length ||
        oldDelegate.bubble != bubble ||
        oldDelegate.cameraX != cameraX ||
        oldDelegate.dragging != dragging;
  }
}
