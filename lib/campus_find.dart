// FlutterFlow Custom Widget: CampusFind. Keep FlutterFlow's generated imports above this line.
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const _ink = Color(0xff351e23);
const _muted = Color(0xff705c57);
const _crimson = Color(0xffb01035);
const _ivory = Color(0xfffffcf6);
const _beigeWhite = Color(0xfffbf6ed);
const _line = Color(0xffe8dccc);
const _sand = Color(0xfff6e6d5);
const _categories = <String, IconData>{
  'Electronics': Icons.headphones_rounded,
  'Bags': Icons.backpack_outlined,
  'Bottles': Icons.water_drop_outlined,
  'Keys': Icons.key_rounded,
  'Clothing': Icons.checkroom_outlined,
  'Accessories': Icons.watch_outlined,
  'Cards & IDs': Icons.badge_outlined,
  'Other': Icons.inventory_2_outlined,
};
const _tabs = ['Explore', 'Saved', 'My reports'];
const _icons = [
  Icons.explore_outlined,
  Icons.bookmark_border_rounded,
  Icons.description_outlined,
];
const _statuses = ['All items', 'Lost', 'Found'];
const _all = 'All categories';
const _brandFont = 'Plus Jakarta Sans';

TextStyle _type(
  double size, [
  FontWeight weight = FontWeight.w600,
  Color color = _ink,
]) => TextStyle(
  fontFamily: _brandFont,
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  color: color,
  letterSpacing: size >= 25 ? -size * .04 : -.2,
);
BorderRadius _round(double n) => BorderRadius.circular(n);
String _day(DateTime d) => d.toIso8601String().split('T').first;
String _ago(DateTime date) {
  final d = DateTime.now().difference(date);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays == 1) return 'Yesterday';
  return '${d.inDays} days ago';
}

String _randomKey() {
  final random = math.Random.secure();
  return List.generate(
    32,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

typedef _Data = Map<String, dynamic>;

class _Item {
  _Item(this.data);
  final _Data data;
  String get id => data['id'];
  String get title => data['title'];
  String get kind => data['kind'];
  String get category => data['category'];
  String get location => data['location'];
  String get description => data['description'];
  String get contact => data['contact'];
  String get photo => data['photo'] ?? '';
  DateTime get created => DateTime.parse(data['created']);
  DateTime get date => DateTime.parse(data['date']);
  bool get mine => data['mine'] == true;
  bool get resolved => data['resolved'] == true;
  int? get sample => data['sample'];
  bool matches(String query) {
    final text = '$title $location $category $description'.toLowerCase();
    return query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every(text.contains);
  }
}

List<_Item> _examples(DateTime start) {
  const rows = [
    (
      'Black headphones',
      'Lost',
      'Electronics',
      'Main Library',
      12,
      'Black over-ear headphones with padded ear cups. Last seen by the study desks on level two.',
    ),
    (
      'Sage water bottle',
      'Found',
      'Bottles',
      'Student Center',
      35,
      'A green metal bottle with a loop on the lid, left near the vending machines.',
    ),
    (
      'White AirPods',
      'Found',
      'Electronics',
      'Science Building',
      68,
      'Two earbuds in a white charging case. Found on a bench outside the entrance.',
    ),
    (
      'Navy backpack',
      'Lost',
      'Bags',
      'North Cafeteria',
      125,
      'Dark blue canvas bag with a front zip pocket. Last seen by the window seats.',
    ),
    (
      'Keys with red strap',
      'Found',
      'Keys',
      'Sports Complex',
      192,
      'A pair of keys on a red fabric loop found near the bleachers.',
    ),
    (
      'Reading glasses',
      'Lost',
      'Accessories',
      'Lecture Hall B',
      260,
      'Tortoiseshell frames, possibly left behind after a lecture.',
    ),
    (
      'Lilac phone',
      'Lost',
      'Electronics',
      'Campus Green',
      363,
      'Phone with a plain lilac case. Last seen on the lawn.',
    ),
    (
      'Brown wallet',
      'Found',
      'Accessories',
      'Arts Building',
      485,
      'A brown leather bifold found in the foyer.',
    ),
    (
      'Green hoodie',
      'Found',
      'Clothing',
      'Main Library',
      1500,
      'Green hooded sweatshirt left in a study room.',
    ),
  ];
  return [
    for (final (index, row) in rows.indexed)
      _Item({
        'id': 'sample-$index',
        'title': row.$1,
        'kind': row.$2,
        'category': row.$3,
        'location': row.$4,
        'description': row.$6,
        'sample': index,
        'contact': '',
        'date': _day(start.subtract(Duration(minutes: row.$5))),
        'created': start.subtract(Duration(minutes: row.$5)).toIso8601String(),
      }),
  ];
}

// With no API, use a self-contained board on this device. A configured API
// never silently falls back to local posts if the server goes offline.
class _Board {
  _Board(String? url)
    : base =
          url == '/'
              ? Uri.base.origin
              : (url ?? '').trim().replaceFirst(RegExp(r'/+$'), '');
  final String base;
  late SharedPreferences prefs;
  late String key;
  late DateTime start;
  bool get local => base.isEmpty;
  String get namespace => 'campusfind:$base:';
  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    key = prefs.getString('${namespace}key') ?? _randomKey();
    if (!await prefs.setString('${namespace}key', key))
      throw StateError('Storage unavailable');
    start =
        DateTime.tryParse(prefs.getString('${namespace}start') ?? '') ??
        DateTime.now();
    await prefs.setString('${namespace}start', start.toIso8601String());
  }

  Set<String> get saved =>
      (prefs.getStringList('${namespace}saved') ?? []).toSet();
  Future<bool> save(Set<String> ids) =>
      prefs.setStringList('${namespace}saved', ids.toList());
  Future<dynamic> _request(String path, [_Data? body]) async {
    final uri = Uri.base.resolve('$base/reports$path');
    final headers = {'X-Board-Key': key};
    final response = await (body == null
            ? http.get(uri, headers: headers)
            : http.post(
              uri,
              headers: {...headers, 'Content-Type': 'application/json'},
              body: jsonEncode(body),
            ))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300)
      throw StateError('Could not update board');
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  List<dynamic> _stored() =>
      jsonDecode(prefs.getString('${namespace}items') ?? '[]');
  Future<void> _write(List<dynamic> items) async {
    if (!await prefs.setString('${namespace}items', jsonEncode(items)))
      throw StateError('Could not save');
  }

  Future<List<_Item>> read() async {
    final List<dynamic> items = local ? _stored() : await _request('');
    return [
      for (final item in items) _Item(item),
      if (local || const bool.fromEnvironment('SHOW_EXAMPLES'))
        ..._examples(start),
    ];
  }

  Future<_Item> create(_Data data) async {
    if (!local) return _Item(await _request('', data));
    final item = {
      ...data,
      'id': _randomKey(),
      'mine': true,
      'created': DateTime.now().toIso8601String(),
    };
    await _write([item, ..._stored()]);
    return _Item(item);
  }

  Future<void> change(String id, {required bool delete}) async {
    if (!local) {
      await _request('/$id/${delete ? 'delete' : 'resolve'}', {});
      return;
    }
    final items = _stored();
    if (delete) {
      items.removeWhere((item) => item['id'] == id);
    } else {
      items.firstWhere((item) => item['id'] == id)['resolved'] = true;
    }
    await _write(items);
  }
}

class CampusFind extends StatefulWidget {
  const CampusFind({
    super.key,
    this.width,
    this.height,
    this.apiBaseUrl,
    this.accountEmail,
    this.onSignOut,
  });
  final double? width;
  final double? height;
  final String? apiBaseUrl;
  final String? accountEmail;
  final VoidCallback? onSignOut;
  @override
  State<CampusFind> createState() => _CampusFindState();
}

class _CampusFindState extends State<CampusFind> {
  late final _board = _Board(widget.apiBaseUrl);
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<_Item> _items = [];
  Set<String> _saved = {};
  int _tab = 0;
  String _kind = _statuses.first, _category = _all;
  bool _newest = true, _loading = true, _error = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_version;
    try {
      if (_loading) await _board.init();
      final items = await _board.read();
      if (!mounted || _version != version) return;
      setState(() {
        _items = items;
        _saved = _board.saved;
        _loading = _error = false;
      });
    } catch (_) {
      if (mounted && _version == version) setState(() => _error = true);
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );
  }

  void _reset([int? index]) {
    setState(() {
      _search.clear();
      _kind = _statuses.first;
      _category = _all;
      _newest = true;
      _tab = index ?? _tab;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (!_board.local && !_loading && index != null) _load();
  }

  Future<void> _toggle(_Item item) async {
    final ids = {..._saved};
    if (!ids.add(item.id)) ids.remove(item.id);
    try {
      if (!await _board.save(ids)) throw StateError('Storage unavailable');
      if (mounted) setState(() => _saved = ids);
    } catch (_) {
      if (mounted)
        _notice('Could not update saved items. Check your device storage.');
    }
  }

  Future<void> _report(BuildContext context) async {
    final item = await showDialog<_Item>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReportForm(board: _board),
    );
    if (!mounted || item == null) return;
    _version++;
    setState(() => _items.insert(0, item));
    _reset(0);
    _notice(
      _board.local
          ? 'Report saved on this device.'
          : 'Your report is on the board.',
    );
  }

  Future<void> _details(BuildContext context, _Item item) async {
    final action = await showDialog<String>(
      context: context,
      builder:
          (_) => _Details(
            item: item,
            saved: _saved.contains(item.id),
            onSave: () => _toggle(item),
          ),
    );
    if (action == null || !mounted) return;
    final delete = action == 'delete';
    try {
      await _board.change(item.id, delete: delete);
      if (!mounted) return;
      _version++;
      setState(() {
        if (delete) {
          _items.removeWhere((i) => i.id == item.id);
        } else {
          item.data['resolved'] = true;
        }
      });
      _notice(
        delete
            ? 'Report deleted.'
            : 'Marked returned. You can still see it in My reports.',
      );
    } catch (_) {
      if (mounted)
        _notice('Could not update this report. Refresh and try again.');
    }
  }

  List<_Item> get _visible {
    final list =
        _items.where((item) {
          if (_tab == 2 ? !item.mine : item.resolved) return false;
          if (_tab == 1 && !_saved.contains(item.id)) return false;
          if (_kind != _statuses.first && item.kind != _kind) return false;
          if (_category != _all && item.category != _category) return false;
          return item.matches(_search.text);
        }).toList();
    list.sort(
      (a, b) =>
          _newest
              ? b.created.compareTo(a.created)
              : a.created.compareTo(b.created),
    );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: _brandFont,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _crimson,
        primary: _crimson,
        onPrimary: _ivory,
        primaryContainer: _sand,
        onPrimaryContainer: _crimson,
        secondaryContainer: _sand,
        onSecondaryContainer: _crimson,
        surface: _ivory,
        surfaceContainerHigh: _beigeWhite,
        surfaceContainer: _beigeWhite,
        onSurface: _ink,
        onSurfaceVariant: _muted,
        outlineVariant: _line,
      ),
      scaffoldBackgroundColor: _beigeWhite,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 46),
          padding: const EdgeInsets.symmetric(horizontal: 19),
          shape: RoundedRectangleBorder(borderRadius: _round(13)),
          textStyle: _type(14, FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _ivory,
        enabledBorder: OutlineInputBorder(
          borderRadius: _round(12),
          borderSide: const BorderSide(color: _line),
        ),
        border: OutlineInputBorder(borderRadius: _round(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
      ),
    );
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Theme(
        data: theme,
        child: LayoutBuilder(
          builder: (context, box) {
            final mobile = box.maxWidth < 825;
            final width = math.min(1160.0, box.maxWidth - (mobile ? 32 : 80));
            return Scaffold(
              body: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _header(context, width, mobile),
                    Expanded(child: _body(context, width, mobile)),
                  ],
                ),
              ),
              bottomNavigationBar:
                  mobile
                      ? NavigationBar(
                        height: 66,
                        backgroundColor: _ivory,
                        indicatorColor: _sand,
                        selectedIndex: _tab,
                        onDestinationSelected: _reset,
                        destinations: [
                          for (int i = 0; i < 3; i++)
                            NavigationDestination(
                              icon: Icon(
                                _icons[i],
                                color: i == _tab ? _crimson : _muted,
                              ),
                              label: _tabs[i],
                            ),
                        ],
                      )
                      : null,
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, double width, bool mobile) => Container(
    height: mobile ? 68 : 80,
    decoration: const BoxDecoration(
      color: _ivory,
      border: Border(bottom: BorderSide(color: _line)),
    ),
    alignment: Alignment.center,
    child: SizedBox(
      width: width,
      child: Row(
        children: [
          InkWell(
            onTap: () => _reset(0),
            borderRadius: _round(8),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: mobile ? 36 : 43,
                      color: _crimson,
                    ),
                    Positioned(
                      top: mobile ? 10 : 11,
                      child: Container(
                        width: mobile ? 11 : 14,
                        height: mobile ? 11 : 14,
                        color: _crimson,
                      ),
                    ),
                    Positioned(
                      top: mobile ? 6 : 7,
                      child: Icon(
                        Icons.search_rounded,
                        size: mobile ? 19 : 22,
                        color: _ivory,
                      ),
                    ),
                  ],
                ),
                Text.rich(
                  TextSpan(
                    text: 'Campus',
                    children: const [
                      TextSpan(text: 'Find', style: TextStyle(color: _crimson)),
                    ],
                  ),
                  style: _type(
                    mobile ? 20 : 24,
                    FontWeight.w800,
                  ).copyWith(letterSpacing: -1),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (!mobile)
            for (int i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: _tab == i ? _crimson : _muted,
                    backgroundColor: _tab == i ? _sand : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 17,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: _round(12)),
                  ),
                  onPressed: () => _reset(i),
                  icon: Icon(_icons[i], size: 19),
                  label: Text(
                    _tabs[i],
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          if (!mobile) const Spacer(),
          if (widget.onSignOut != null) ...[
            PopupMenuButton<String>(
              tooltip: 'Account',
              onSelected: (value) {
                if (value == 'sign-out') widget.onSignOut!();
              },
              itemBuilder:
                  (_) => [
                    if (widget.accountEmail != null)
                      PopupMenuItem<String>(
                        enabled: false,
                        child: Text(
                          widget.accountEmail!,
                          style: _type(12.5, FontWeight.w600, _muted),
                        ),
                      ),
                    const PopupMenuItem<String>(
                      value: 'sign-out',
                      child: Row(
                        children: [
                          Icon(Icons.logout_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Sign out'),
                        ],
                      ),
                    ),
                  ],
              icon: const Icon(Icons.account_circle_outlined, color: _muted),
            ),
            SizedBox(width: mobile ? 2 : 8),
          ],
          FilledButton.icon(
            onPressed: _loading ? null : () => _report(context),
            style:
                mobile
                    ? FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(40, 40),
                    )
                    : null,
            icon: const Icon(Icons.add_rounded, size: 21),
            label: Text(width < 336 ? 'Report' : 'Report item'),
          ),
        ],
      ),
    ),
  );

  Widget _body(BuildContext context, double width, bool mobile) {
    if (_loading) {
      if (!_error) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load the board.'),
            TextButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }
    final items = _visible;
    final cols =
        width >= 960
            ? 4
            : width >= 665
            ? 3
            : width >= 294
            ? 2
            : 1;
    final gap = mobile ? 12.0 : 22.0;
    final cardWidth = (width - gap * (cols - 1)) / cols;
    final small = cardWidth < 222;
    final filtered =
        _search.text.isNotEmpty ||
        _kind != _statuses.first ||
        _category != _all;
    return Center(
      child: SizedBox(
        width: width,
        child: RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    SizedBox(height: mobile ? 12 : 28),
                    _hero(width, mobile),
                    SizedBox(height: mobile ? 16 : 26),
                    _filters(width),
                    if (_error)
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Refresh failed. Try again'),
                      ),
                    SizedBox(height: mobile ? 14 : 22),
                  ],
                ),
              ),
              if (items.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      children: [
                        Icon(
                          filtered ? Icons.search_off_rounded : _icons[_tab],
                          size: 44,
                          color: _crimson,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          filtered
                              ? 'No matching items'
                              : [
                                'No items yet',
                                'No saved items',
                                'No reports yet',
                              ][_tab],
                          style: _type(20, FontWeight.w800),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          filtered
                              ? 'Try another keyword or clear your filters.'
                              : _tab == 1
                              ? 'Tap the bookmark on an item to keep it here.'
                              : 'Report a lost or found item to get started.',
                          style: _type(14, FontWeight.w500, _muted),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed:
                              filtered
                                  ? () => _reset()
                                  : _tab == 1
                                  ? () => _reset(0)
                                  : () => _report(context),
                          child: Text(
                            filtered
                                ? 'Clear filters'
                                : _tab == 1
                                ? 'Explore items'
                                : 'Report item',
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SliverGrid(
                  delegate: SliverChildBuilderDelegate((context, i) {
                    final item = items[i];
                    return _Card(
                      item: item,
                      small: small,
                      saved: _saved.contains(item.id),
                      onSave: () => _toggle(item),
                      onTap: () => _details(context, item),
                    );
                  }, childCount: items.length),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: gap,
                    mainAxisSpacing: gap,
                    mainAxisExtent: cardWidth / 1.5 + (small ? 98 : 110),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  child: Text(
                    _board.local
                        ? 'Local demo • Reports stay on this device'
                        : 'CampusFind • Meet in a public place for handoffs.',
                    textAlign: TextAlign.center,
                    style: _type(12, FontWeight.w500, _muted),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(double width, bool mobile) {
    final compact = width < 590;
    final title = ['Lost & found', 'Saved items', 'My reports'][_tab];
    final subtitle =
        [
          'Find what you lost or help someone get it back.',
          'Quick access to items you bookmarked.',
          'Manage your posts and mark items returned.',
        ][_tab];
    return ClipRRect(
      borderRadius: _round(mobile ? 18 : 24),
      child: ColoredBox(
        color: _sand,
        child: SizedBox(
          height: compact ? 164 : 226,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                bottom: compact ? 56 : 0,
                width: compact ? width * .52 : math.min(width * .60, 563.0),
                child: ShaderMask(
                  shaderCallback:
                      (rect) => LinearGradient(
                        colors: const [Colors.transparent, Colors.black],
                        stops: [compact ? 0.12 : 0, compact ? 0.52 : 0.28],
                      ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: Image.asset(
                    'assets/images/campus.png',
                    fit: BoxFit.fill,
                    alignment: Alignment.centerRight,
                    errorBuilder: (_, e, s) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 15 : 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: width * .53,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            title,
                            style: _type(compact ? 28 : 46, FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: compact ? width * .52 : width * .54,
                        child: Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _type(
                            compact ? 12 : 16,
                            FontWeight.w500,
                            const Color(0xff644544),
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 13 : 22),
                      Container(
                        width:
                            compact
                                ? double.infinity
                                : math.min(width * .5, 505),
                        height: compact ? 44 : 54,
                        decoration: BoxDecoration(
                          borderRadius: _round(14),
                          color: _ivory,
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x12702a19),
                              blurRadius: 15,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: TextField(
                          controller: _search,
                          textAlignVertical: TextAlignVertical.center,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
                          style: _type(compact ? 13 : 15, FontWeight.w500),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: _muted,
                            ),
                            suffixIcon:
                                _search.text.isEmpty
                                    ? null
                                    : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () => setState(_search.clear),
                                      icon: const Icon(Icons.close, size: 19),
                                    ),
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: 'Search by item or location',
                            hintStyle: _type(
                              compact ? 13 : 15,
                              FontWeight.w500,
                              _muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filters(double width) {
    final tight = width < 705;
    final tiny = width < 356;
    Widget menu(
      String label,
      IconData icon,
      List<String> options,
      String value,
      ValueChanged<String> onSelect,
    ) => PopupMenuButton<String>(
      tooltip: label,
      initialValue: value,
      onSelected: onSelect,
      itemBuilder:
          (_) => [
            for (final entry in options)
              PopupMenuItem(
                value: entry,
                child: Row(
                  children: [
                    Expanded(child: Text(entry)),
                    if (entry == value)
                      const Icon(Icons.check, color: _crimson),
                  ],
                ),
              ),
          ],
      child: Container(
        height: 42,
        padding: EdgeInsets.symmetric(horizontal: tight ? 9 : 14),
        decoration: BoxDecoration(
          color: value != options.first ? _sand : _ivory,
          border: Border.all(color: value != options.first ? _crimson : _line),
          borderRadius: _round(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: _ink),
            if (!tight) ...[
              const SizedBox(width: 8),
              Text(value, style: _type(13, FontWeight.w700)),
              const SizedBox(width: 8),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
            ],
          ],
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            for (final label in _statuses)
              Padding(
                padding: EdgeInsets.only(right: tiny ? 3 : 7),
                child: ChoiceChip(
                  selected: _kind == label,
                  onSelected: (_) => setState(() => _kind = label),
                  showCheckmark: false,
                  shape: const StadiumBorder(),
                  side: BorderSide(color: _kind == label ? _crimson : _line),
                  selectedColor: _crimson,
                  backgroundColor: _ivory,
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        tiny
                            ? 0
                            : tight
                            ? 4
                            : 12,
                    vertical: tight ? 8 : 11,
                  ),
                  label: Text(
                    label,
                    style: _type(
                      tight ? 12 : 14,
                      FontWeight.w700,
                      _kind == label ? _ivory : _ink,
                    ),
                  ),
                ),
              ),
            const Spacer(),
            if (!_board.local && !tight)
              IconButton(
                onPressed: _load,
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh_rounded, color: _muted),
              ),
            menu(
              'Filter by category',
              Icons.tune_rounded,
              [_all, ..._categories.keys],
              _category,
              (v) => setState(() => _category = v),
            ),
            SizedBox(width: tiny ? 4 : 10),
            menu(
              'Sort by date',
              Icons.swap_vert_rounded,
              ['Newest first', 'Oldest first'],
              _newest ? 'Newest first' : 'Oldest first',
              (v) => setState(() => _newest = v == 'Newest first'),
            ),
          ],
        ),
        if (tight && (_category != _all || !_newest))
          Wrap(
            spacing: 8,
            children: [
              if (_category != _all)
                InputChip(
                  label: Text(_category),
                  onDeleted: () => setState(() => _category = _all),
                ),
              if (!_newest)
                InputChip(
                  label: const Text('Oldest first'),
                  onDeleted: () => setState(() => _newest = true),
                ),
            ],
          ),
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.item);
  final _Item item;
  @override
  Widget build(BuildContext context) {
    final index = item.sample;
    final placeholder = ColoredBox(
      color: _sand,
      child: Center(
        child: Icon(
          _categories[item.category] ?? Icons.inventory_2_outlined,
          color: _crimson,
          size: 52,
        ),
      ),
    );
    if (index != null) {
      // The nine examples share a single 3 x 3 image atlas.
      return LayoutBuilder(
        builder:
            (_, box) => ClipRect(
              child: OverflowBox(
                alignment: Alignment((index % 3) - 1.0, (index ~/ 3) - 1.0),
                minWidth: box.maxWidth * 3,
                maxWidth: box.maxWidth * 3,
                minHeight: box.maxHeight * 3,
                maxHeight: box.maxHeight * 3,
                child: Image.asset(
                  'assets/images/items.png',
                  fit: BoxFit.fill,
                  errorBuilder: (_, e, s) => placeholder,
                ),
              ),
            ),
      );
    }
    if (item.photo.isEmpty) return placeholder;
    return Image.memory(
      base64Decode(item.photo),
      fit: BoxFit.cover,
      errorBuilder: (_, e, s) => placeholder,
    );
  }
}

class _LocationMap extends StatelessWidget {
  const _LocationMap({
    required this.location,
    this.kind = 'Found',
    this.height = 158,
  });
  final String location;
  final String kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final label = location.trim();
    final seed = (label.isEmpty ? 'campus' : label.toLowerCase()).hashCode;
    final random = math.Random(seed + 7);
    final pin = Alignment(
      random.nextDouble() - .5,
      random.nextDouble() * .45 - .35,
    );
    return Semantics(
      label: 'Map preview for ${label.isEmpty ? 'campus' : label}',
      child: ClipRRect(
        borderRadius: _round(14),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _CampusMapPainter(seed)),
              ),
              Align(alignment: pin, child: const _MapPin()),
              const Positioned(top: 9, right: 9, child: _MapCompass()),
              Positioned(
                left: 10,
                right: 10,
                bottom: 9,
                child: _MapLabel(location: label, kind: kind),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin();
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 46,
    height: 50,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          bottom: 4,
          child: Container(
            width: 24,
            height: 7,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: .16),
              borderRadius: const BorderRadius.all(Radius.elliptical(24, 7)),
            ),
          ),
        ),
        const Icon(Icons.location_on_rounded, color: _ivory, size: 48),
        const Icon(Icons.location_on_rounded, color: _crimson, size: 40),
      ],
    ),
  );
}

class _MapCompass extends StatelessWidget {
  const _MapCompass();
  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _ivory.withValues(alpha: .92),
      border: Border.all(color: _line),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.navigation_rounded, size: 11, color: _crimson),
        Text('N', style: _type(8, FontWeight.w800, _muted)),
      ],
    ),
  );
}

class _MapLabel extends StatelessWidget {
  const _MapLabel({required this.location, required this.kind});
  final String location;
  final String kind;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: _ivory.withValues(alpha: .95),
      borderRadius: _round(9),
      boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 6)],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.place_rounded, size: 14, color: _crimson),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            location.isEmpty
                ? 'Campus location'
                : '${kind == 'Lost' ? 'Last seen' : 'Found'} at $location',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _type(11.5, FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// A small schematic campus map. It is decorative, not GPS: the pin position
/// is derived from the location text so the same place looks the same.
class _CampusMapPainter extends CustomPainter {
  _CampusMapPainter(this.seed);
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xffefe5d3),
    );

    final lawn = Paint()..color = const Color(0xffdde7cc);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            w * random.nextDouble() * .8,
            h * random.nextDouble() * .8,
            w * (.1 + random.nextDouble() * .18),
            h * (.12 + random.nextDouble() * .22),
          ),
          const Radius.circular(16),
        ),
        lawn,
      );
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          w * (.08 + random.nextDouble() * .16),
          h * (.6 + random.nextDouble() * .22),
        ),
        width: w * .16,
        height: h * .2,
      ),
      Paint()..color = const Color(0xffcadfe2),
    );

    final xs = <double>[
      0,
      w * (.14 + random.nextDouble() * .08),
      w * (.48 + random.nextDouble() * .08),
      w * (.8 + random.nextDouble() * .08),
      w,
    ];
    final ys = <double>[
      0,
      h * (.2 + random.nextDouble() * .08),
      h * (.55 + random.nextDouble() * .08),
      h * (.82 + random.nextDouble() * .06),
      h,
    ];

    const colors = [
      Color(0xffe7d7be),
      Color(0xfff0e4cf),
      Color(0xffe0cfb4),
      Color(0xffeadcc5),
    ];
    final outline =
        Paint()
          ..color = const Color(0x2e705c57)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    for (var i = 0; i < xs.length - 1; i++) {
      for (var j = 0; j < ys.length - 1; j++) {
        final cell = Rect.fromLTRB(
          xs[i],
          ys[j],
          xs[i + 1],
          ys[j + 1],
        ).deflate(w * .04);
        if (cell.width < 16 || cell.height < 14) continue;
        for (var k = 0, count = 1 + random.nextInt(2); k < count; k++) {
          final bw = cell.width * (.3 + random.nextDouble() * .55);
          final bh = cell.height * (.3 + random.nextDouble() * .55);
          final shape = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              cell.left + random.nextDouble() * (cell.width - bw),
              cell.top + random.nextDouble() * (cell.height - bh),
              bw,
              bh,
            ),
            const Radius.circular(4),
          );
          canvas.drawRRect(
            shape,
            Paint()..color = colors[random.nextInt(colors.length)],
          );
          canvas.drawRRect(shape, outline);
        }
      }
    }

    final casing =
        Paint()
          ..color = const Color(0xfffbf7ee)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
    final road =
        Paint()
          ..color = const Color(0xfff5edde)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
    final lane =
        Paint()
          ..color = const Color(0xffe6d8c2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    final width = math.max(7.0, w * .045);
    for (final x in xs.skip(1).take(xs.length - 2)) {
      canvas.drawLine(
        Offset(x, -8),
        Offset(x, h + 8),
        casing..strokeWidth = width + 5,
      );
      canvas.drawLine(
        Offset(x, -8),
        Offset(x, h + 8),
        road..strokeWidth = width,
      );
      canvas.drawLine(Offset(x, -8), Offset(x, h + 8), lane);
    }
    for (final y in ys.skip(1).take(ys.length - 2)) {
      canvas.drawLine(
        Offset(-8, y),
        Offset(w + 8, y),
        casing..strokeWidth = width + 5,
      );
      canvas.drawLine(
        Offset(-8, y),
        Offset(w + 8, y),
        road..strokeWidth = width,
      );
      canvas.drawLine(Offset(-8, y), Offset(w + 8, y), lane);
    }

    final tree = Paint()..color = const Color(0xffa9bf8b);
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(w * random.nextDouble(), h * random.nextDouble()),
        1.6 + random.nextDouble() * 1.8,
        tree,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CampusMapPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

class _Badge extends StatelessWidget {
  const _Badge(this.item);
  final _Item item;
  @override
  Widget build(BuildContext context) {
    final lost = item.kind == 'Lost';
    final color =
        item.resolved
            ? _crimson
            : lost
            ? const Color(0xff97112e)
            : const Color(0xff38562c);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color:
            item.resolved
                ? _sand
                : lost
                ? const Color(0xffffe1e4)
                : const Color(0xffe6efd7),
        borderRadius: _round(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: color),
          const SizedBox(width: 5),
          Text(
            item.resolved ? 'Returned' : item.kind,
            style: _type(12, FontWeight.w800, color),
          ),
        ],
      ),
    );
  }
}

class _Bookmark extends StatelessWidget {
  const _Bookmark(this.saved, this.onSave);
  final bool saved;
  final VoidCallback onSave;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: saved ? 'Remove from saved' : 'Save item',
    onPressed: onSave,
    padding: EdgeInsets.zero,
    icon: Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: _ivory,
        boxShadow: [BoxShadow(color: Color(0x13000000), blurRadius: 8)],
      ),
      child: Icon(
        saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        size: 20,
        color: saved ? _crimson : _ink,
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.item,
    required this.small,
    required this.saved,
    required this.onSave,
    required this.onTap,
  });
  final _Item item;
  final bool small, saved;
  final VoidCallback onSave, onTap;

  Widget _lineOfText(IconData icon, String text) => Row(
    children: [
      Icon(icon, size: small ? 14 : 16, color: _muted),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _type(small ? 11 : 13, FontWeight.w500, _muted),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _ivory,
      borderRadius: _round(18),
      border: Border.all(color: _line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0a522515),
          offset: Offset(0, 4),
          blurRadius: 12,
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: _round(18),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(aspectRatio: 1.5, child: _Photo(item)),
              Padding(
                padding: EdgeInsets.all(small ? 10 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _type(small ? 14 : 17, FontWeight.w800),
                    ),
                    const SizedBox(height: 7),
                    _lineOfText(Icons.location_on_outlined, item.location),
                    const SizedBox(height: 5),
                    _lineOfText(Icons.schedule_rounded, _ago(item.created)),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            left: small ? 7 : 13,
            top: small ? 8 : 13,
            child: _Badge(item),
          ),
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey("open-${item.title}"),
                onTap: onTap,
                child: Semantics(label: 'Open ${item.title}', button: true),
                hoverColor: _crimson.withValues(alpha: .035),
              ),
            ),
          ),
          if (!item.resolved)
            Positioned(
              right: small ? 0 : 5,
              top: small ? 0 : 5,
              child: _Bookmark(saved, onSave),
            ),
        ],
      ),
    ),
  );
}

class _Details extends StatefulWidget {
  const _Details({
    required this.item,
    required this.saved,
    required this.onSave,
  });
  final _Item item;
  final bool saved;
  final Future<void> Function() onSave;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  late bool saved = widget.saved;
  bool deleting = false;
  String message = '';
  Future<void> _email() async {
    final item = widget.item;
    final uri = Uri(
      scheme: 'mailto',
      path: item.contact,
      query: 'subject=${Uri.encodeComponent('CampusFind: ${item.title}')}',
    );
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {}
    if (mounted)
      setState(
        () => message = 'No email app available. Copy the email address above.',
      );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final date = MaterialLocalizations.of(context).formatMediumDate(item.date);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 26),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: _round(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  AspectRatio(aspectRatio: 1.5, child: _Photo(item)),
                  Positioned(top: 15, left: 16, child: _Badge(item)),
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Row(
                      children: [
                        if (!item.resolved)
                          _Bookmark(saved, () async {
                            await widget.onSave();
                            if (mounted) setState(() => saved = !saved);
                          }),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: _ivory,
                            foregroundColor: _ink,
                          ),
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      item.category,
                      style: _type(13, FontWeight.w700, _crimson),
                    ),
                    const SizedBox(height: 4),
                    Text(item.title, style: _type(24, FontWeight.w800)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          size: 18,
                          color: _muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text(item.location, style: _type(15))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _LocationMap(location: item.location, kind: item.kind),
                    const SizedBox(height: 10),
                    Text(
                      '${item.kind} on $date  •  Posted ${_ago(item.created)}',
                      style: _type(13, FontWeight.w500, _muted),
                    ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(item.description, style: _type(15, FontWeight.w500)),
                    ],
                    const Divider(height: 32),
                    if (item.sample != null)
                      Text(
                        'Example report • No real contact. Create a report to try it yourself.',
                        style: _type(14, FontWeight.w600, _muted),
                      )
                    else if (item.mine) ...[
                      Text(
                        item.contact,
                        style: _type(14, FontWeight.w500, _muted),
                      ),
                      const SizedBox(height: 16),
                      if (!item.resolved && !deleting)
                        FilledButton.icon(
                          onPressed: () => Navigator.pop(context, 'resolve'),
                          icon: const Icon(Icons.done_rounded),
                          label: const Text('Mark as returned'),
                        ),
                      if (deleting)
                        const Text('Permanently delete your report?'),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (deleting)
                            TextButton(
                              onPressed: () => setState(() => deleting = false),
                              child: const Text('Cancel'),
                            ),
                          TextButton(
                            onPressed: () {
                              if (deleting) {
                                Navigator.pop(context, 'delete');
                              } else {
                                setState(() => deleting = true);
                              }
                            },
                            child: Text(
                              deleting ? 'Delete permanently' : 'Delete report',
                              style: const TextStyle(color: Color(0xffb62e27)),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              item.contact,
                              style: _type(14),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy email',
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: item.contact),
                              );
                              if (mounted)
                                setState(() => message = 'Email copied.');
                            },
                            icon: const Icon(Icons.copy_rounded, size: 19),
                          ),
                        ],
                      ),
                      FilledButton.icon(
                        onPressed: _email,
                        icon: const Icon(Icons.mail_outline_rounded),
                        label: Text(
                          item.kind == 'Lost'
                              ? 'Contact owner'
                              : 'Contact finder',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        message.isEmpty
                            ? 'Confirm a unique detail and meet in a public place.'
                            : message,
                        style: _type(12, FontWeight.w500, _muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.board});
  final _Board board;
  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, String>{};
  final _location = TextEditingController();
  String _kind = 'Lost',
      _category = _categories.keys.first,
      _photo = '',
      _error = '';
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void dispose() {
    _location.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 78,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      final data = await file.readAsBytes();
      if (!mounted) return;
      if (data.length > 750000 ||
          data.length < 12 ||
          !(data[0] == 255 && data[1] == 216 ||
              data[0] == 137 && data[1] == 80 ||
              ascii.decode(data.sublist(8, 12), allowInvalid: true) ==
                  'WEBP')) {
        setState(() => _error = 'Choose a JPG, PNG or WebP under 750 KB.');
        return;
      }
      setState(() {
        _photo = base64Encode(data);
        _error = '';
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not load this photo. Try another image.',
        );
    }
  }

  Future<void> _post() async {
    if (_busy || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final result = await widget.board.create({
        ..._fields,
        'kind': _kind,
        'date': _day(_date),
        'category': _category,
        'photo': _photo,
      });
      if (mounted) Navigator.of(context).pop(result);
    } catch (_) {
      if (mounted)
        setState(() {
          _busy = false;
          _error =
              widget.board.local
                  ? 'Could not save. Check device storage or remove the photo.'
                  : 'Could not post. Check your connection and try again.';
        });
    }
  }

  Widget _field(
    String name,
    String label,
    int max, {
    String? hint,
    TextEditingController? controller,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(name),
      controller: controller,
      maxLength: max,
      maxLines: name == 'description' ? 3 : 1,
      keyboardType: name == 'contact' ? TextInputType.emailAddress : null,
      textCapitalization:
          name == 'contact'
              ? TextCapitalization.none
              : TextCapitalization.sentences,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        alignLabelWithHint: true,
      ),
      validator: (input) {
        final text = input?.trim() ?? '';
        if (text.isEmpty && name != 'description') return 'Required';
        if (name == 'contact' &&
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
          return 'Enter a valid email address';
        }
        return null;
      },
      onSaved: (v) => _fields[name] = v!.trim(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: _round(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Report an item',
                          style: _type(23, FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Lost', label: Text('I lost it')),
                      ButtonSegment(value: 'Found', label: Text('I found it')),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (v) => setState(() => _kind = v.first),
                  ),
                  const SizedBox(height: 20),
                  _field('title', 'Item name', 60, hint: 'e.g. Green notebook'),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in _categories.keys)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) => setState(() => _category = v!),
                  ),
                  const SizedBox(height: 16),
                  _field(
                    'location',
                    _kind == 'Lost' ? 'Last seen at' : 'Found at',
                    80,
                    hint: 'Building or campus area',
                    controller: _location,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_location.text.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _LocationMap(
                        location: _location.text,
                        kind: _kind,
                        height: 132,
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final chosen = await showDatePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                        initialDate: _date,
                      );
                      if (chosen != null && mounted)
                        setState(() => _date = chosen);
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 17),
                    label: Text(
                      '$_kind on ${MaterialLocalizations.of(context).formatMediumDate(_date)}',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _field(
                    'description',
                    'Description (optional)',
                    500,
                    hint: 'Color, brand or distinct features',
                  ),
                  Row(
                    children: [
                      if (_photo.isNotEmpty)
                        SizedBox.square(
                          dimension: 52,
                          child: Image.memory(
                            base64Decode(_photo),
                            fit: BoxFit.cover,
                          ),
                        ),
                      TextButton.icon(
                        onPressed: _choosePhoto,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(
                          _photo.isEmpty
                              ? 'Add photo (optional)'
                              : 'Change photo',
                        ),
                      ),
                      if (_photo.isNotEmpty)
                        IconButton(
                          onPressed: () => setState(() => _photo = ''),
                          tooltip: 'Remove photo',
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _field('contact', 'Contact email', 120),
                  Text(
                    widget.board.local
                        ? 'Local demo. Your report stays on this device.'
                        : 'Your email and photo will be visible to everyone on this board. Avoid personal documents.',
                    style: _type(13, FontWeight.w500, _muted),
                  ),
                  if (_error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _error,
                        style: const TextStyle(color: _crimson),
                      ),
                    ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _post,
                    child: Text(_busy ? 'Saving…' : 'Post report'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
