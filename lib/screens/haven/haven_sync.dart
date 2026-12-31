/// 随机匹配 —— 全国范围的随机交友（高仿真模拟，全部本地生成，不联网）
///
/// 像交友 App 的「随机匹配」：按下按钮 → 扫描全国 → 匹配到一个人，
/// 展示头像、城市、距离、年龄、职业、简介、共同兴趣与匹配度。
/// 所有资料均为演示用的假数据，不代表真实用户。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/haven_widgets.dart';
import '../../widgets/spring_tap.dart';
import '../chat_screen.dart';

class _MatchPerson {
  const _MatchPerson({
    required this.name,
    required this.age,
    required this.city,
    required this.km,
    required this.zodiac,
    required this.height,
    required this.edu,
    required this.job,
    required this.bio,
    required this.want,
    required this.tags,
    required this.match,
    required this.seed,
    required this.online,
  });

  final String name;
  final int age;
  final String city;
  final int km;
  final String zodiac;
  final String height;
  final String edu;
  final String job;
  final String bio;
  final String want;
  final List<String> tags;
  final int match;
  final int seed;
  final bool online;

  String get distanceText =>
      km < 1000 ? '$km km' : '${(km / 1000).toStringAsFixed(1)} 千公里';
}

const List<String> _kCities = <String>[
  '北京', '上海', '广州', '深圳', '成都', '杭州', '南京', '武汉', '西安', '长沙',
  '重庆', '苏州', '厦门', '青岛', '郑州', '天津', '昆明', '哈尔滨', '济南', '福州',
];

const List<String> _kNames = <String>[
  '林知夏', '阿柚', '鹿鸣', '南枝', '苏打水', '小熊软糖', '桑桑', '陈记盐汽水',
  'Kiki', '一颗青柠', '晚风', '奶油小方', '江月', '小满', '芋泥波波', '白桃',
  '温酒', '阿橘', '橘子汽水', '沈清', '夏至', '许屿', '小鹿', '阿绵',
];

const List<String> _kJobs = <String>[
  '插画师', '在读研究生', '咖啡师', '平面设计师', '图书编辑', '产品经理',
  '小学老师', '独立摄影师', '设计师', '甜品店老板', '律师助理', '翻译',
];

const List<String> _kEdu = <String>[
  '本科 · 本地高校', '在读研究生', '海归硕士', '本科 · 设计学院', '本科 · 师范大学',
];

const List<String> _kZodiac = <String>[
  '白羊座', '金牛座', '双子座', '巨蟹座', '狮子座', '处女座',
  '天秤座', '天蝎座', '射手座', '摩羯座', '水瓶座', '双鱼座',
];

const List<String> _kHeights = <String>[
  '158cm', '160cm', '163cm', '165cm', '168cm', '170cm', '172cm',
];

const List<String> _kBios = <String>[
  '慢热，但熟了话很多。周末喜欢逛旧书店和喝手冲，习惯把喜欢的东西记在备忘录里。想认识一个能安静待在一起的人。',
  '养了一只橘猫，会做一桌家常菜。最近在学烘焙，第一锅饼干有点糊，但味道意外不错。',
  '夜跑爱好者和耳机收藏家，喜欢在江边听歌走很久，想认识一个不用解释就能聊天的人。',
  '喜欢胶片和日落，不太会自拍，真人比头像好看一点。平时话不多，但约着出去就很开心。',
  '在附近读书，闲的时候看电影，最近在学做甜点。希望认识一个能互相说说生活的人。',
  '一个人住，喜欢把房间收拾得很干净，周末在家煮汤。性格安静，但也喜欢热闹的夜晚。',
  '咖啡续命，喜欢小动物，想慢一点认识一个人。不怎么熬夜，但聊天会到很晚。',
  '安静但有趣，能聊文学也能聊八卦。最近在学吉他，弹得还不太好，但很有耐心。',
  '喜欢爬山和露营，周末总在路上。想找个人一起看风景、一起煮咖啡、一起吐槽生活。',
  '喜欢拍照，会带你去很多小众的地方，比如街角的花店和傍晚的天桥。',
  '上班族一枚，朝九晚六，回家就会做个简单的晚饭。想认识真诚、不着急的人。',
  '会画画，也会做手工。生活节奏比较慢，希望认识一个能慢慢相处的人。',
];

const List<String> _kWant = <String>[
  '想认识：真诚、不急着定义关系的人。',
  '想认识：可以一起散步、一起吃饭的人。',
  '想认识：聊得来，也愿意把话说清楚的人。',
  '想认识：喜欢猫、咖啡馆和看展的人。',
  '想认识：一起逛超市也很有意思的人。',
  '想认识：情绪稳定、有边界感的人。',
  '想认识：热爱生活、愿意一起尝试新鲜事的人。',
  '想认识：能安静相处，也能一起大笑的人。',
];

const List<List<String>> _kTags = <List<String>>[
  <String>['手冲咖啡', '猫', '逛书店', '日剧'],
  <String>['夜跑', '电影', '做饭', '旅行'],
  <String>['胶片', '日落', '独立音乐', '拍照'],
  <String>['烘焙', '甜品', '治愈', '探店'],
  <String>['读书', '咖啡馆', '慢热', '手办'],
  <String>['露营', '爬山', '摄影', '户外'],
  <String>['追剧', '美食', '旅行', '游戏'],
  <String>['画画', '手工', '绿植', '陶艺'],
  <String>['钢琴', '古典乐', '展览', '散步'],
  <String>['宠物', '瑜伽', '早睡', '煮汤'],
];

const List<String> _kSearchLines = <String>[
  '正在全国范围里寻找……',
  '正在翻看同频的笔记……',
  '正在确认共同兴趣……',
  '马上就好，TA 快出现了……',
];

class HavenSyncView extends StatefulWidget {
  const HavenSyncView({super.key});

  @override
  State<HavenSyncView> createState() => _HavenSyncViewState();
}

class _HavenSyncViewState extends State<HavenSyncView>
    with SingleTickerProviderStateMixin {
  bool _searching = false;
  _MatchPerson? _person;
  int _matchCount = 0;

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  final _random = math.Random();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  _MatchPerson _pick() {
    final n = _random.nextInt(1000);
    final city = _kCities[n % _kCities.length];
    final km = 30 + (n % 3900);
    return _MatchPerson(
      name: _kNames[n % _kNames.length],
      age: 19 + (n % 8),
      city: city,
      km: km,
      zodiac: _kZodiac[n % _kZodiac.length],
      height: _kHeights[(n ~/ 3) % _kHeights.length],
      edu: _kEdu[n % _kEdu.length],
      job: _kJobs[(n ~/ 5) % _kJobs.length],
      bio: _kBios[n % _kBios.length],
      want: _kWant[(n ~/ 7) % _kWant.length],
      tags: _kTags[n % _kTags.length],
      match: 68 + (n % 31),
      seed: 1000 + n,
      online: n % 3 != 0,
    );
  }

  void _startMatch() {
    if (_searching) return;
    setState(() {
      _searching = true;
      _person = null;
    });

    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _person = _pick();
        _searching = false;
        _matchCount++;
      });
    });
  }

  void _greet(_MatchPerson p) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChatScreen()),
    );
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
            title: '随机匹配',
            note: '全国随机 · 高仿真模拟',
          ),
        ),
        FadeUpIn(
          delay: const Duration(milliseconds: 40),
          child: _buildHeader(),
        ),
        const SizedBox(height: HavenSpace.md),
        FadeUpIn(
          delay: const Duration(milliseconds: 80),
          child: _buildStage(),
        ),
        const SizedBox(height: HavenSpace.md),
        if (_person != null && !_searching)
          FadeUpIn(
            delay: const Duration(milliseconds: 100),
            child: _buildPersonCard(_person!),
          ),
        const SizedBox(height: HavenSpace.sm),
        Text(
          '以上均为演示用的模拟资料，不代表真实用户，也不会被保存。',
          textAlign: TextAlign.center,
          style: HavenColors.footnote,
        ),
      ],
    );
  }

  // ── 顶部说明 ────────────────────────────────────────────────────

  Widget _buildHeader() {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(Icons.public_rounded, size: 17, color: HavenColors.rose),
          const SizedBox(width: 6),
          Text('全国 31 个省 · 128,000+ 人在线',
              style: HavenColors.cardTitle),
          const Spacer(),
          if (_matchCount > 0)
            Text('已匹配 $_matchCount 次', style: HavenColors.small),
        ],
      ),
    );
  }

  // ── 匹配状态区 ──────────────────────────────────────────────────

  Widget _buildStage() {
    if (_searching) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: Column(
          children: <Widget>[
            RotationTransition(
              turns: _spin,
              child: Icon(Icons.all_inclusive_rounded,
                  size: 34, color: HavenColors.rose),
            ),
            const SizedBox(height: HavenSpace.sm),
            Text(_kSearchLines[_matchCount % _kSearchLines.length],
                style: HavenColors.label),
            const SizedBox(height: HavenSpace.xxs),
            Text('一点点耐心，会遇到对的人', style: HavenColors.small),
          ],
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(HavenSpace.lg),
      child: Column(
        children: <Widget>[
          Text(
            _person == null ? '按下按钮，遇见一个陌生人' : '已经匹配到人了',
            style: HavenColors.cardTitle,
          ),
          const SizedBox(height: HavenSpace.xs),
          Text(
            _person == null
                ? '全国范围随机抽取，每次都是新的人'
                : '不喜欢？再点一次就好',
            textAlign: TextAlign.center,
            style: HavenColors.small,
          ),
          const SizedBox(height: HavenSpace.md),
          HavenButton(
            label: _person == null ? '开始随机匹配' : '再匹配一次',
            expand: true,
            height: 46,
            onPressed: _startMatch,
          ),
        ],
      ),
    );
  }

  // ── 匹配结果卡 ──────────────────────────────────────────────────

  Widget _buildPersonCard(_MatchPerson p) {
    return Container(
      padding: const EdgeInsets.all(HavenSpace.md),
      decoration: BoxDecoration(
        color: HavenColors.glassOpaque,
        borderRadius: BorderRadius.circular(HavenColors.radiusSm),
        border: Border.all(color: HavenColors.glassBorder),
        boxShadow: HavenColors.glassShadow(lift: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  MoeAvatar(seed: p.seed, size: 62, circular: true),
                  if (p.online)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: HavenColors.rose,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: HavenColors.glassOpaque,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: HavenSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HavenColors.viewTitle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${p.age} 岁', style: HavenColors.small),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${p.city} · ${p.distanceText}',
                        style: HavenColors.small),
                    const SizedBox(height: 2),
                    Text(
                      '${p.job} · ${p.zodiac} · ${p.height}',
                      style: HavenColors.small,
                    ),
                    const SizedBox(height: 2),
                    Text(p.online ? '当前在线' : '最近活跃',
                        style: HavenColors.small),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: HavenColors.roseWash,
                  borderRadius: BorderRadius.circular(HavenColors.radiusChip),
                  border: Border.all(
                    color: HavenColors.roseEdge.withValues(alpha: 0.35),
                  ),
                ),
                child: Text('匹配 ${p.match}%',
                    style: TextStyle(
                      fontFamily: HavenColors.sans,
                      fontSize: 12,
                      color: HavenColors.rose,
                    )),
              ),
            ],
          ),
          const SizedBox(height: HavenSpace.md),
          Text(p.bio, style: HavenColors.body),
          const SizedBox(height: HavenSpace.sm),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final t in p.tags)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: HavenColors.glassSunken,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(t, style: HavenColors.small),
                ),
            ],
          ),
          const SizedBox(height: HavenSpace.sm),
          Text(p.want, style: HavenColors.small),
          const SizedBox(height: HavenSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: HavenButton(
                  label: '打个招呼',
                  expand: true,
                  height: 44,
                  onPressed: () => _greet(p),
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              HavenButton(
                label: '再匹配',
                type: HavenButtonType.ghost,
                height: 44,
                onPressed: _startMatch,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
