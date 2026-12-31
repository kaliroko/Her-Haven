/// 同城心动 —— 同城交友（模拟数据，全部本地生成，不联网）
///
/// 定位：像同城交友 App 一样浏览「附近认真认识的人」——
/// 距离、活跃时间、资料卡、兴趣标签、喜欢与打招呼。
/// 所有资料都是演示用的假数据，不会上传，也不代表真实用户。
library;

import 'package:flutter/material.dart';

import '../../theme/haven.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/haven_widgets.dart';
import '../../widgets/spring_tap.dart';
import '../chat_screen.dart';

class _Person {
  const _Person({
    required this.id,
    required this.name,
    required this.initial,
    required this.age,
    required this.km,
    required this.active,
    required this.job,
    required this.bio,
    required this.tags,
    required this.online,
    required this.match,
    required this.colorIndex,
  });

  final int id;
  final String name;
  final String initial;
  final int age;
  final double km;
  final String active;
  final String job;
  final String bio;
  final List<String> tags;
  final bool online;
  final int match;
  final int colorIndex;

  String get distanceText => km < 1
      ? '${(km * 1000).round()}m'
      : '${km.toStringAsFixed(1)}km';
}

const List<String> _kNames = <String>[
  '林知夏', '阿柚', '鹿鸣', '南枝', '苏打水', '小熊软糖', '桑桑', '陈记盐汽水',
  'Kiki', '一颗青柠', '晚风', '奶油小方', '江月', '小满', '芋泥波波', '白桃',
];

const List<String> _kJobs = <String>[
  '插画师', '研究生', '咖啡师', '设计师', '编辑', '产品经理', '老师', '独立摄影师',
];

const List<String> _kBios = <String>[
  '慢热，但熟了话很多。周末喜欢逛旧书店和喝手冲。',
  '养了一只橘猫，会做一桌家常菜，求一个陪我散步的人。',
  '夜跑爱好者和耳机收藏家，想认识一个不用解释就能聊天的人。',
  '喜欢胶片和日落，不太会自拍，真人比头像好看一点。',
  '在附近读书，闲的时候看电影，最近在学做甜点。',
  '一个人住，喜欢把房间收拾得很干净，周末在家煮汤。',
  '想找个能一起吃夜宵、一起吐槽生活的人，不着急。',
  '咖啡续命，喜欢小动物，想慢一点认识一个人。',
  '安静但有趣，能聊文学也能聊八卦，希望遇到真诚的人。',
  '喜欢爬山和露营，周末总在路上，想找个人一起看看风景。',
];

const List<List<String>> _kTags = <List<String>>[
  <String>['手冲咖啡', '猫', '逛书店'],
  <String>['夜跑', '电影', '做饭'],
  <String>['胶片', '日落', '独立音乐'],
  <String>['烘焙', '甜品', '治愈'],
  <String>['读书', '咖啡馆', '慢热'],
  <String>['露营', '爬山', '摄影'],
  <String>['追剧', '美食', '旅行'],
  <String>['画画', '手工', '绿植'],
];

const List<String> _kActive = <String>[
  '刚刚在线', '3 分钟前', '12 分钟前', '1 小时前', '2 小时前', '今天来过',
];

class HavenSyncView extends StatefulWidget {
  const HavenSyncView({super.key});

  @override
  State<HavenSyncView> createState() => _HavenSyncViewState();
}

class _HavenSyncViewState extends State<HavenSyncView> {
  static const List<String> _filters = <String>['全部', '在线', '附近', '高匹配'];

  final Set<int> _liked = <int>{};
  final Set<int> _greeted = <int>{};
  int _filter = 0;
  int _round = 0;

  List<_Person> _people = const <_Person>[];

  @override
  void initState() {
    super.initState();
    _people = _generate(_round);
  }

  List<_Person> _generate(int round) {
    final rnd = List<int>.generate(40, (i) => (i * 37 + round * 53 + 17) % 97);
    final list = <_Person>[];
    for (int i = 0; i < 8; i++) {
      final n = rnd[i];
      final km = ((n % 86) + 3) / 10.0 + (i == 0 ? 0.0 : 0.1);
      final online = n % 3 != 0;
      final age = 19 + (n % 8);
      final match = 68 + (n % 31);
      list.add(_Person(
        id: i + round * 10,
        name: _kNames[(n + i * 3 + round) % _kNames.length],
        initial: '',
        age: age,
        km: km,
        active: online ? _kActive[n % 3] : _kActive[3 + n % 3],
        job: _kJobs[(n + i) % _kJobs.length],
        bio: _kBios[(n + i * 2 + round) % _kBios.length],
        tags: _kTags[(n + i) % _kTags.length],
        online: online,
        match: match,
        colorIndex: (n + i) % 8,
      ));
    }
    return list;
  }

  List<_Person> get _visible {
    List<_Person> list = List<_Person>.of(_people);
    switch (_filter) {
      case 1:
        list = list.where((p) => p.online).toList();
        break;
      case 2:
        list = list.where((p) => p.km <= 3.0).toList();
        break;
      case 3:
        list = list.where((p) => p.match >= 90).toList();
        break;
    }
    return list;
  }

  void _refresh() {
    setState(() {
      _round++;
      _people = _generate(_round);
    });
  }

  void _like(_Person p) {
    final was = _liked.contains(p.id);
    setState(() {
      if (was) {
        _liked.remove(p.id);
      } else {
        _liked.add(p.id);
      }
    });
    if (!was && p.match >= 85) {
      _showMatch(p);
    } else if (!was) {
      showHavenToast(context, '已把心意告诉对方，等待回应');
    }
  }

  void _greet(_Person p) {
    setState(() => _greeted.add(p.id));
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChatScreen()),
    );
  }

  void _openProfile(_Person p) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ProfileSheet(
        person: p,
        liked: _liked.contains(p.id),
        onLike: () {
          Navigator.of(context).pop();
          _like(p);
        },
        onGreet: () {
          Navigator.of(context).pop();
          _greet(p);
        },
      ),
    );
  }

  Future<void> _showMatch(_Person p) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: HavenColors.bgSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HavenColors.radiusCard),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _Avatar(person: p, size: 62),
              const SizedBox(height: HavenSpace.sm),
              Text('你们互相心动了',
                  style: HavenColors.viewTitle),
              const SizedBox(height: HavenSpace.xs),
              Text(
                '你和 ${p.name} 都点了喜欢 · 匹配度 ${p.match}%',
                textAlign: TextAlign.center,
                style: HavenColors.small,
              ),
              const SizedBox(height: HavenSpace.lg),
              HavenButton(
                label: '打个招呼',
                expand: true,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _greet(p);
                },
              ),
              const SizedBox(height: HavenSpace.xs),
              SpringTap(
                onTap: () => Navigator.of(ctx).pop(),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('再看看', style: HavenColors.small),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final list = _visible;

    return ListView(
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, 6, HavenSpace.page, 30 + bottom),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      children: <Widget>[
        FadeUpIn(
          child: HavenSectionTitle(
            title: '同城心动',
            note: '附近认真认识的人',
          ),
        ),
        FadeUpIn(
          delay: const Duration(milliseconds: 40),
          child: _buildLocationBar(),
        ),
        const SizedBox(height: HavenSpace.sm),
        FadeUpIn(
          delay: const Duration(milliseconds: 80),
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: HavenSpace.xs),
              itemBuilder: (context, i) => HavenChip(
                label: _filters[i],
                selected: _filter == i,
                onTap: () => setState(() => _filter = i),
              ),
            ),
          ),
        ),
        const SizedBox(height: HavenSpace.sm),
        if (list.isEmpty)
          FadeUpIn(
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('这里暂时没有人',
                      style: HavenColors.cardTitle),
                  const SizedBox(height: HavenSpace.xxs),
                  Text('换个筛选条件，或者换一批看看', style: HavenColors.small),
                ],
              ),
            ),
          )
        else
          for (int i = 0; i < list.length; i++)
            FadeUpIn(
              delay: Duration(milliseconds: 50 + i * 25),
              child: Padding(
                padding: const EdgeInsets.only(bottom: HavenSpace.sm),
                child: _PersonCard(
                  person: list[i],
                  liked: _liked.contains(list[i].id),
                  greeted: _greeted.contains(list[i].id),
                  onTap: () => _openProfile(list[i]),
                  onLike: () => _like(list[i]),
                  onGreet: () => _greet(list[i]),
                ),
              ),
            ),
        const SizedBox(height: HavenSpace.xs),
        Center(
          child: SpringTap(
            onTap: _refresh,
            pressedScale: 0.95,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text('换一批看看', style: HavenColors.label),
            ),
          ),
        ),
        const SizedBox(height: HavenSpace.sm),
        Text(
          '以上均为演示用的模拟资料，不代表真实用户',
          textAlign: TextAlign.center,
          style: HavenColors.footnote,
        ),
      ],
    );
  }

  Widget _buildLocationBar() {
    final online = _people.where((p) => p.online).length;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(Icons.location_on_outlined,
              size: 17, color: HavenColors.rose),
          const SizedBox(width: 6),
          Text('上海 · 静安', style: HavenColors.cardTitle),
          const SizedBox(width: 8),
          Text('约 ${online * 12 + 34} 人在线', style: HavenColors.small),
          const Spacer(),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: HavenColors.rose,
            ),
          ),
          const SizedBox(width: 5),
          Text('正在附近', style: HavenColors.small),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// 头像
// ══════════════════════════════════════════════════════════════════

class _Avatar extends StatelessWidget {
  const _Avatar({required this.person, this.size = 52});

  final _Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    const palette = <Color>[
      Color(0xFF5E8C7B),
      Color(0xFF8A9A6B),
      Color(0xFFBFA277),
      Color(0xFF7E98AB),
      Color(0xFFC98A5E),
      Color(0xFF8C7F74),
      Color(0xFF6F8F7E),
      Color(0xFF9B8E6C),
    ];
    final color = palette[person.colorIndex % palette.length];
    final letter = person.name.isEmpty ? '?' : person.name.substring(0, 1);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: HavenColors.serif,
          fontSize: size * 0.38,
          color: color,
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// 资料卡
// ══════════════════════════════════════════════════════════════════

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.person,
    required this.liked,
    required this.greeted,
    required this.onTap,
    required this.onLike,
    required this.onGreet,
  });

  final _Person person;
  final bool liked;
  final bool greeted;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback onGreet;

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        padding: const EdgeInsets.all(HavenSpace.md),
        decoration: BoxDecoration(
          color: HavenColors.glassOpaque,
          borderRadius: BorderRadius.circular(HavenColors.radiusSm),
          border: Border.all(color: HavenColors.glassBorder),
          boxShadow: HavenColors.glassShadow(lift: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    _Avatar(person: person, size: 50),
                    if (person.online)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: const Color(0xFF5E8C7B),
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
                              person.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HavenColors.cardTitle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('${person.age}',
                              style: HavenColors.small),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${person.job} · ${person.distanceText} · ${person.active}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HavenColors.small,
                      ),
                    ],
                  ),
                ),
                SpringTap(
                  onTap: onLike,
                  pressedScale: 0.85,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 22,
                      color: liked
                          ? HavenColors.rose
                          : HavenColors.inkFaint,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: HavenSpace.sm),
            Text(
              person.bio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: HavenColors.body,
            ),
            const SizedBox(height: HavenSpace.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final t in person.tags)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: HavenColors.glassSunken,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(t, style: HavenColors.small),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text('匹配 ${person.match}%', style: HavenColors.small),
              ],
            ),
            const SizedBox(height: HavenSpace.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: HavenButton(
                    label: greeted ? '继续聊' : '打个招呼',
                    expand: true,
                    height: 40,
                    onPressed: onGreet,
                  ),
                ),
                const SizedBox(width: HavenSpace.xs),
                HavenButton(
                  label: liked ? '已喜欢' : '喜欢',
                  type: HavenButtonType.ghost,
                  height: 40,
                  onPressed: onLike,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// 资料详情
// ══════════════════════════════════════════════════════════════════

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({
    required this.person,
    required this.liked,
    required this.onLike,
    required this.onGreet,
  });

  final _Person person;
  final bool liked;
  final VoidCallback onLike;
  final VoidCallback onGreet;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
          HavenSpace.page, HavenSpace.md, HavenSpace.page, HavenSpace.lg + bottom),
      decoration: BoxDecoration(
        color: HavenColors.bgSoft,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(HavenColors.radiusCard),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: HavenColors.hairline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: HavenSpace.lg),
          Row(
            children: <Widget>[
              _Avatar(person: person, size: 66),
              const SizedBox(width: HavenSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            person.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HavenColors.viewTitle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${person.age} 岁', style: HavenColors.small),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${person.job} · ${person.distanceText}',
                      style: HavenColors.small,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      person.online ? '当前在线' : person.active,
                      style: HavenColors.small,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: HavenSpace.md),
          Text(
            person.bio,
            style: HavenColors.body,
          ),
          const SizedBox(height: HavenSpace.md),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final t in person.tags)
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
          const SizedBox(height: HavenSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: HavenButton(
                  label: '打个招呼',
                  expand: true,
                  onPressed: onGreet,
                ),
              ),
              const SizedBox(width: HavenSpace.xs),
              HavenButton(
                label: liked ? '已喜欢' : '喜欢',
                type: HavenButtonType.ghost,
                onPressed: onLike,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
