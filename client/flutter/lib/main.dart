import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'src/data/suwayomi_api.dart';

const _ink = Color(0xFF100D18);
const _surface = Color(0xFF191522);
const _surfaceAlt = Color(0xFF211B2D);
const _violet = Color(0xFF9B75E8);
const _lavender = Color(0xFFD7C4FF);
const _muted = Color(0xFFAAA1B9);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(MangaKanApp(preferences: preferences));
}

class MangaKanApp extends StatelessWidget {
  const MangaKanApp({super.key, required this.preferences});
  final SharedPreferences preferences;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manga_kan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _ink,
        colorScheme: const ColorScheme.dark(
          primary: _violet,
          secondary: _lavender,
          surface: _surface,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surfaceAlt,
          hintStyle: const TextStyle(color: _muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(.06)),
          ),
        ),
      ),
      home: MangaKanShell(preferences: preferences),
    );
  }
}

enum _Destination { discover, library, sources, downloads, settings }

class MangaKanShell extends StatefulWidget {
  const MangaKanShell({super.key, required this.preferences});
  final SharedPreferences preferences;

  @override
  State<MangaKanShell> createState() => _MangaKanShellState();
}

class _MangaKanShellState extends State<MangaKanShell> {
  _Destination _destination = _Destination.discover;
  late final TextEditingController _serverController;
  bool _connected = false;
  bool _checking = false;
  SuwayomiApi? _api;
  Future<List<SuwayomiSource>>? _sourcesFuture;
  Future<List<SuwayomiManga>>? _libraryFuture;
  String? _connectionMessage;

  @override
  void initState() {
    super.initState();
    _serverController = TextEditingController(
      text: widget.preferences.getString('server_url') ?? '',
    );
  }

  @override
  void dispose() {
    _api?.close();
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final raw = _serverController.text.trim();
    if (raw.isEmpty) {
      setState(() => _connectionMessage = 'Enter your Suwayomi server address.');
      return;
    }
    final normalized = raw.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      setState(() => _connectionMessage = 'Use a valid http:// or https:// address.');
      return;
    }
    setState(() {
      _checking = true;
      _connectionMessage = null;
    });
    try {
      final api = SuwayomiApi(serverUrl: normalized);
      try {
        await api.checkConnection();
      } catch (_) {
        api.close();
        rethrow;
      }
      if (!mounted) {
        api.close();
        return;
      }
      await widget.preferences.setString('server_url', normalized);
      _api?.close();
      setState(() {
        _api = api;
        _sourcesFuture = api.getSources();
        _libraryFuture = api.getLibrary();
        _connected = true;
        _connectionMessage = 'GraphQL server reachable. Manga_kan is connected.';
      });
    } catch (_) {
      setState(() {
        _connected = false;
        _connectionMessage = 'Could not reach the server. Check the URL, network and server status.';
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  String get _title => switch (_destination) {
    _Destination.discover => 'Discover',
    _Destination.library => 'My library',
    _Destination.sources => 'Sources',
    _Destination.downloads => 'Downloads',
    _Destination.settings => 'Settings',
  };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 850;
      final content = _buildContent();
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              if (desktop) _desktopNavigation(),
              Expanded(
                child: Column(
                  children: [
                    _topBar(desktop),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: content,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: desktop ? null : _mobileNavigation(),
      );
    });
  }

  Widget _desktopNavigation() {
    return Container(
      width: 248,
      padding: const EdgeInsets.fromLTRB(18, 24, 12, 18),
      decoration: BoxDecoration(
        color: _surface.withOpacity(.72),
        border: Border(right: BorderSide(color: Colors.white.withOpacity(.06))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brand(),
          const SizedBox(height: 38),
          const Padding(
            padding: EdgeInsets.only(left: 12, bottom: 12),
            child: Text('YOUR SPACE', style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 1.8, fontWeight: FontWeight.w700)),
          ),
          ..._navItems(compact: false),
          const Spacer(),
          _serverStatus(),
        ],
      ),
    );
  }

  Widget _brand() => Row(
    children: [
      Container(
        width: 42, height: 42,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_violet, Color(0xFF6240A5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 23),
      ),
      const SizedBox(width: 11),
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Manga_kan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -.5)),
          Text('漫画館  ·  YOUR STORY SPACE', style: TextStyle(fontSize: 8, color: _muted, letterSpacing: .8)),
        ],
      ),
    ],
  );

  List<Widget> _navItems({required bool compact}) {
    const items = [
      (_Destination.discover, Icons.explore_outlined, 'Discover'),
      (_Destination.library, Icons.collections_bookmark_outlined, 'Library'),
      (_Destination.sources, Icons.travel_explore_rounded, 'Sources'),
      (_Destination.downloads, Icons.download_for_offline_outlined, 'Downloads'),
      (_Destination.settings, Icons.settings_outlined, 'Settings'),
    ];
    return items.map((item) {
      final selected = _destination == item.$1;
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _destination = item.$1),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? _violet.withOpacity(.16) : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(item.$2, size: 20, color: selected ? _lavender : _muted),
                if (!compact) ...[
                  const SizedBox(width: 12),
                  Text(item.$3, style: TextStyle(color: selected ? Colors.white : _muted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                ],
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _mobileNavigation() {
    const items = [
      (_Destination.discover, Icons.explore_outlined, 'Discover'),
      (_Destination.library, Icons.collections_bookmark_outlined, 'Library'),
      (_Destination.sources, Icons.travel_explore_rounded, 'Sources'),
      (_Destination.downloads, Icons.download_for_offline_outlined, 'Downloads'),
      (_Destination.settings, Icons.settings_outlined, 'Settings'),
    ];
    return NavigationBar(
      backgroundColor: _surface,
      selectedIndex: _destination.index,
      onDestinationSelected: (index) => setState(() => _destination = _Destination.values[index]),
      destinations: items.map((item) => NavigationDestination(icon: Icon(item.$2), label: item.$3)).toList(),
    );
  }

  Widget _topBar(bool desktop) {
    return Padding(
      padding: EdgeInsets.fromLTRB(desktop ? 30 : 20, 22, desktop ? 34 : 20, 14),
      child: Row(
        children: [
          if (!desktop) ...[_brand(), const Spacer()],
          if (desktop) Text(_title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          if (!desktop) IconButton(onPressed: () => setState(() => _destination = _Destination.settings), icon: const Icon(Icons.tune_rounded)),
          if (desktop) const Spacer(),
          if (desktop) _serverStatus(),
        ],
      ),
    );
  }

  Widget _serverStatus() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(color: _surfaceAlt, borderRadius: BorderRadius.circular(30)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: _connected ? const Color(0xFF63D6A1) : Colors.orangeAccent, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(_connected ? 'Server connected' : 'Server not connected', style: const TextStyle(fontSize: 11, color: _muted)),
      ],
    ),
  );

  Widget _buildContent() => switch (_destination) {
    _Destination.discover => _discover(),
    _Destination.library => _library(),
    _Destination.sources => _sources(),
    _Destination.downloads => _emptyState(Icons.download_for_offline_outlined, 'Read anywhere', 'Downloaded chapters will be available here for offline reading.'),
    _Destination.settings => _settings(),
  };

  Widget _discover() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF302047), Color(0xFF1B1727), Color(0xFF171321)]),
                  border: Border.all(color: _lavender.withOpacity(.12)),
                ),
                child: Stack(
                  children: [
                    Positioned(right: 8, top: 0, child: Icon(Icons.auto_stories_rounded, size: 115, color: _lavender.withOpacity(.08))),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('漫画館  /  THE HOUSE OF STORIES', style: TextStyle(color: _lavender, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 18),
                        const Text('Every story\nhas a home.', style: TextStyle(fontSize: 34, height: 1.08, fontWeight: FontWeight.w900, letterSpacing: -1.1)),
                        const SizedBox(height: 12),
                        const Text('Discover manga, manhwa, manhua and more.', style: TextStyle(color: _muted, fontSize: 13)),
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          onPressed: () => setState(() => _destination = _Destination.sources),
                          icon: const Icon(Icons.explore_outlined, size: 18),
                          label: const Text('Explore sources'),
                          style: FilledButton.styleFrom(backgroundColor: _violet, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search titles, authors and genres'),
                onSubmitted: (_) => setState(() => _destination = _Destination.sources),
              ),
              const SizedBox(height: 28),
              const Text('Make it yours', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              const Text('Your reading space, across every screen.', style: TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth > 760 ? 3 : (box.maxWidth > 470 ? 2 : 1);
                final cards = [
                  _Feature(Icons.library_add_outlined, 'Build your library', 'Collect favourites and keep your reading organised.'),
                  _Feature(Icons.auto_awesome_outlined, 'Pick up anywhere', 'Keep your reading progress in one place.'),
                  _Feature(Icons.offline_pin_outlined, 'Read offline', 'Keep chapters ready for when you are away.'),
                ];
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 12, mainAxisSpacing: 12, mainAxisExtent: 132),
                  itemCount: cards.length,
                  itemBuilder: (context, index) => Container(
                    padding: const EdgeInsets.all(17),
                    decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: Colors.white.withValues(alpha: .05))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(cards[index].icon, color: _lavender, size: 22),
                      const SizedBox(height: 12),
                      Text(cards[index].title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(cards[index].description, style: const TextStyle(color: _muted, fontSize: 11, height: 1.35)),
                    ]),
                  ),
                );
              }),
              if (!_connected) ...[
                const SizedBox(height: 24),
                _connectPrompt(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _connectPrompt() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: _surfaceAlt, borderRadius: BorderRadius.circular(17)),
    child: Row(
      children: [
        const Icon(Icons.link_rounded, color: _lavender, size: 25),
        const SizedBox(width: 13),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Connect your server', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text('Link your Suwayomi server to start using your sources and library.', style: TextStyle(color: _muted, fontSize: 11)),
        ])),
        TextButton(onPressed: () => setState(() => _destination = _Destination.settings), child: const Text('Set up')),
      ],
    ),
  );

  Widget _sources() {
    if (_sourcesFuture == null) {
      return _emptyState(
        Icons.travel_explore_rounded,
        'Explore sources',
        'Connect your Suwayomi server to browse installed manga sources.',
      );
    }
    return FutureBuilder<List<SuwayomiSource>>(
      future: _sourcesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _loadError(
            'Could not load sources',
            snapshot.error.toString(),
            () => setState(() => _sourcesFuture = _api?.getSources()),
          );
        }
        final sources = snapshot.data ?? const <SuwayomiSource>[];
        if (sources.isEmpty) {
          return _emptyState(
            Icons.travel_explore_rounded,
            'No sources installed',
            'Install compatible sources on your Suwayomi server, then refresh this screen.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            final future = _api?.getSources();
            if (future == null) return;
            setState(() => _sourcesFuture = future);
            await future;
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            itemCount: sources.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${sources.length} installed sources',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                );
              }
              final source = sources[index - 1];
              return Container(
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white.withValues(alpha: .05)),
                ),
                child: ListTile(
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _violet.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.menu_book_rounded, color: _lavender),
                  ),
                  title: Text(
                    source.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${source.language.toUpperCase()} · ${source.supportsLatest ? 'Latest updates available' : 'Search source'}',
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: _muted),
                  onTap: () => _openSourceSearch(source),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _library() {
    if (_libraryFuture == null) {
      return _emptyState(
        Icons.collections_bookmark_outlined,
        'Your library starts here',
        'Connect your Suwayomi server to load your saved manga.',
      );
    }
    return FutureBuilder<List<SuwayomiManga>>(
      future: _libraryFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _loadError(
            'Could not load your library',
            snapshot.error.toString(),
            () => setState(() => _libraryFuture = _api?.getLibrary()),
          );
        }
        final manga = snapshot.data ?? const <SuwayomiManga>[];
        if (manga.isEmpty) {
          return _emptyState(
            Icons.collections_bookmark_outlined,
            'Your library is empty',
            'Add manga from one of your sources and it will appear here.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            final future = _api?.getLibrary();
            if (future == null) return;
            setState(() => _libraryFuture = future);
            await future;
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            itemCount: manga.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = manga[index];
              return Container(
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white.withValues(alpha: .05)),
                ),
                child: ListTile(
                  onTap: () => _openManga(item),
                  leading: const Icon(Icons.auto_stories_rounded, color: _lavender),
                  title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    [item.author, item.artist].whereType<String>().where((v) => v.isNotEmpty).join(' · ').isEmpty
                        ? 'Saved in your library'
                        : [item.author, item.artist].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _loadError(String title, String message, VoidCallback retry) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: _lavender, size: 36),
              const SizedBox(height: 14),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 14),
              OutlinedButton.icon(onPressed: retry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
            ],
          ),
        ),
      );

  Future<void> _openManga(SuwayomiManga manga) async {
    final api = _api;
    if (api == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MangaDetailsPage(api: api, manga: manga),
      ),
    );
  }

  Future<void> _openSourceSearch(SuwayomiSource source) async {
    final api = _api;
    if (api == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SourceSearchPage(api: api, source: source),
      ),
    );
  }

  Widget _settings() => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      const Text('Preferences and connections', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Configure how Manga_kan connects to your reading library.', style: TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 25),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Suwayomi server', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          const Text('Enter the address of your server. Use a reachable LAN or HTTPS address.', style: TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 16),
          TextField(controller: _serverController, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Server URL', hintText: 'http://192.168.1.10:4567')),
          const SizedBox(height: 14),
          Row(children: [
            FilledButton.icon(
              onPressed: _checking ? null : _connect,
              icon: _checking ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.link, size: 17),
              label: Text(_checking ? 'Checking…' : 'Save and test'),
            ),
            const SizedBox(width: 10),
            if (_connected) const Icon(Icons.check_circle, color: Color(0xFF63D6A1)),
          ]),
          if (_connectionMessage != null) ...[
            const SizedBox(height: 12),
            Text(_connectionMessage!, style: TextStyle(fontSize: 12, color: _connected ? const Color(0xFF63D6A1) : Colors.orangeAccent)),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(18)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('About Manga_kan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('漫画館  ·  A home for every story.', style: TextStyle(color: _lavender)),
          SizedBox(height: 5),
          Text('Version 0.1.0 · Early development', style: TextStyle(color: _muted, fontSize: 11)),
          SizedBox(height: 10),
          Text('The product logo will be added when the final artwork is supplied.', style: TextStyle(color: _muted, fontSize: 11)),
        ]),
      ),
    ],
  );

  Widget _emptyState(IconData icon, String title, String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(color: _violet.withOpacity(.13), borderRadius: BorderRadius.circular(23)), child: Icon(icon, color: _lavender, size: 34)),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 12, height: 1.5)),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: () => setState(() => _destination = _Destination.settings), child: const Text('Configure server')),
        ]),
      ),
    ),
  );
}

class _Feature {
  const _Feature(this.icon, this.title, this.description);
  final IconData icon;
  final String title;
  final String description;
}


class SourceSearchPage extends StatefulWidget {
  const SourceSearchPage({super.key, required this.api, required this.source});

  final SuwayomiApi api;
  final SuwayomiSource source;

  @override
  State<SourceSearchPage> createState() => _SourceSearchPageState();
}

class _SourceSearchPageState extends State<SourceSearchPage> {
  final _searchController = TextEditingController();
  Future<List<SuwayomiManga>>? _results;
  int _page = 1;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search({bool nextPage = false}) {
    if (!nextPage) _page = 1;
    setState(() {
      _results = widget.api.searchSource(
        sourceId: widget.source.id,
        query: _searchController.text.trim(),
        page: _page,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.source.displayName)),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.source.displayName}',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    onPressed: _search,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _results == null
                  ? const Center(
                      child: Text(
                        'Search this source to discover manga.',
                        style: TextStyle(color: _muted),
                      ),
                    )
                  : FutureBuilder<List<SuwayomiManga>>(
                      future: _results,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                snapshot.error.toString(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: _muted),
                              ),
                            ),
                          );
                        }
                        final items = snapshot.data ?? const <SuwayomiManga>[];
                        if (items.isEmpty) {
                          return const Center(
                            child: Text('No results found.', style: TextStyle(color: _muted)),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final manga = items[index];
                            return Container(
                              decoration: BoxDecoration(
                                color: _surface,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ListTile(
                                leading: const Icon(Icons.menu_book_rounded, color: _lavender),
                                title: Text(manga.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(
                                  [manga.author, manga.artist].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                                  style: const TextStyle(color: _muted, fontSize: 11),
                                ),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MangaDetailsPage(api: widget.api, manga: manga))),
                                trailing: manga.inLibrary
                                    ? const Icon(Icons.bookmark_added_rounded, color: _lavender)
                                    : const Icon(Icons.chevron_right_rounded, color: _muted),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      );
}

class MangaDetailsPage extends StatefulWidget {
  const MangaDetailsPage({super.key, required this.api, required this.manga});

  final SuwayomiApi api;
  final SuwayomiManga manga;

  @override
  State<MangaDetailsPage> createState() => _MangaDetailsPageState();
}

class _MangaDetailsPageState extends State<MangaDetailsPage> {
  late Future<SuwayomiManga> _details;

  @override
  void initState() {
    super.initState();
    _details = widget.api.getManga(widget.manga.id);
  }

  void _retry() => setState(() => _details = widget.api.getManga(widget.manga.id));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Manga details')),
        body: FutureBuilder<SuwayomiManga>(
          future: _details,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_rounded, color: _lavender, size: 34),
                      const SizedBox(height: 12),
                      Text(snapshot.error.toString(), textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(onPressed: _retry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                    ],
                  ),
                ),
              );
            }
            final manga = snapshot.data!;
            final chapters = manga.chapters;
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 112,
                          height: 158,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(color: _surfaceAlt, borderRadius: BorderRadius.circular(14)),
                          child: manga.thumbnailUrl == null
                              ? const Icon(Icons.auto_stories_rounded, color: _lavender, size: 38)
                              : Image.network(
                                  manga.thumbnailUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.auto_stories_rounded, color: _lavender, size: 38),
                                ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(manga.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, height: 1.15)),
                              const SizedBox(height: 9),
                              if (manga.author?.isNotEmpty == true)
                                Text('Author: ${manga.author}', style: const TextStyle(color: _muted, fontSize: 12)),
                              if (manga.artist?.isNotEmpty == true)
                                Text('Artist: ${manga.artist}', style: const TextStyle(color: _muted, fontSize: 12)),
                              const SizedBox(height: 10),
                              Text('${chapters.length} chapters', style: const TextStyle(color: _lavender, fontSize: 12, fontWeight: FontWeight.w700)),
                              if (manga.genres.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(spacing: 5, runSpacing: 5, children: manga.genres.take(6).map((g) => Chip(label: Text(g, style: const TextStyle(fontSize: 10)), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero)).toList()),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (manga.description?.isNotEmpty == true)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Text(manga.description!, style: const TextStyle(color: _muted, fontSize: 13, height: 1.5)),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Chapters', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                        Text('${chapters.length} available', style: const TextStyle(color: _muted, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                if (chapters.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: Text('No chapters are available from this source.', style: TextStyle(color: _muted))),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final chapter = chapters[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                          child: Container(
                            decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(12)),
                            child: ListTile(
                              leading: const Icon(Icons.menu_book_rounded, color: _lavender),
                              title: Text(chapter.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              subtitle: Text(chapter.pageCount > 0 ? '${chapter.pageCount} pages' : 'Tap to read', style: const TextStyle(color: _muted, fontSize: 11)),
                              trailing: chapter.isDownloaded
                                  ? const Icon(Icons.download_done_rounded, color: Color(0xFF63D6A1))
                                  : const Icon(Icons.chevron_right_rounded, color: _muted),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ChapterReaderPage(api: widget.api, mangaTitle: manga.title, chapter: chapter),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      childCount: chapters.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            );
          },
        ),
      );
}

class ChapterReaderPage extends StatefulWidget {
  const ChapterReaderPage({
    super.key,
    required this.api,
    required this.mangaTitle,
    required this.chapter,
  });

  final SuwayomiApi api;
  final String mangaTitle;
  final SuwayomiChapter chapter;

  @override
  State<ChapterReaderPage> createState() => _ChapterReaderPageState();
}

class _ChapterReaderPageState extends State<ChapterReaderPage> {
  late Future<List<String>> _pages;
  final PageController _pageController = PageController();
  bool _showControls = true;
  bool _horizontal = false;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pages = widget.api.getChapterPages(widget.chapter.id);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _pages = widget.api.getChapterPages(widget.chapter.id));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: FutureBuilder<List<String>>(
          future: _pages,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: _lavender));
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.broken_image_outlined, color: _lavender, size: 42),
                      const SizedBox(height: 14),
                      const Text('Pages could not be loaded', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text(snapshot.error.toString(), textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 12)),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(onPressed: _retry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
                    ],
                  ),
                ),
              );
            }
            final pages = snapshot.data ?? const <String>[];
            if (pages.isEmpty) {
              return const Center(child: Text('This chapter has no readable pages.', style: TextStyle(color: _muted)));
            }
            return Stack(
              children: [
                GestureDetector(
                  onTap: () => setState(() => _showControls = !_showControls),
                  child: PageView.builder(
                    controller: _pageController,
                    scrollDirection: _horizontal ? Axis.horizontal : Axis.vertical,
                    itemCount: pages.length,
                    onPageChanged: (index) => setState(() => _currentPage = index),
                    itemBuilder: (context, index) => InteractiveViewer(
                      minScale: 1,
                      maxScale: 4,
                      child: Center(
                        child: Image.network(
                          pages[index],
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                          loadingBuilder: (context, child, progress) => progress == null
                              ? child
                              : Center(
                                  child: CircularProgressIndicator(
                                    color: _lavender,
                                    value: progress.expectedTotalBytes == null
                                        ? null
                                        : progress.cumulativeBytesLoaded / progress.expectedTotalBytes!,
                                  ),
                                ),
                          errorBuilder: (_, __, ___) => const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.image_not_supported_outlined, color: _muted, size: 36),
                                SizedBox(height: 8),
                                Text('Page image unavailable', style: TextStyle(color: _muted)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_showControls)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        color: Colors.black.withOpacity(.72),
                        child: Row(
                          children: [
                            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(widget.mangaTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                  Text(widget.chapter.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 10)),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: _horizontal ? 'Vertical reading' : 'Horizontal reading',
                              onPressed: () => setState(() {
                                _horizontal = !_horizontal;
                                _pageController.jumpToPage(_currentPage);
                              }),
                              icon: Icon(_horizontal ? Icons.swap_vert_rounded : Icons.swap_horiz_rounded, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_showControls)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Container(
                        color: Colors.black.withOpacity(.72),
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                        child: Row(
                          children: [
                            Text('${_currentPage + 1} / ${pages.length}', style: const TextStyle(fontSize: 11, color: _muted)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Slider(
                                value: _currentPage.toDouble(),
                                min: 0,
                                max: (pages.length - 1).toDouble(),
                                onChanged: (value) => _pageController.jumpToPage(value.round()),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
