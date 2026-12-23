import 'dart:convert';

import 'package:http/http.dart' as http;

/// Small, typed GraphQL adapter for the Suwayomi server.
///
/// Suwayomi's GraphQL endpoint is the supported client API. REST endpoints
/// under /api/v1 are deprecated and may be absent on newer server releases.
class SuwayomiApi {
  SuwayomiApi({
    required String serverUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  })  : _baseUri = Uri.parse(_normalizeServerUrl(serverUrl)),
        _client = client ?? http.Client();

  final Uri _baseUri;
  final http.Client _client;
  final Duration timeout;

  static String _normalizeServerUrl(String value) {
    final normalized = value.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Enter a valid http:// or https:// server URL.');
    }
    return normalized;
  }

  Uri get endpoint => _baseUri.replace(
        path: '${_baseUri.path.replaceAll(RegExp(r'/+$'), '')}/api/graphql',
        query: null,
        fragment: null,
      );

  Future<Map<String, dynamic>> _query(
    String query, {
    Map<String, dynamic> variables = const {},
  }) async {
    final response = await _client
        .post(
          endpoint,
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'query': query, 'variables': variables}),
        )
        .timeout(timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SuwayomiApiException(
        'Server returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const SuwayomiApiException('The server returned an invalid GraphQL response.');
    }

    final errors = decoded['errors'];
    if (errors is List && errors.isNotEmpty) {
      final messages = errors
          .whereType<Map<String, dynamic>>()
          .map((error) => error['message']?.toString())
          .whereType<String>()
          .toList();
      throw SuwayomiApiException(
        messages.isEmpty ? 'The GraphQL request failed.' : messages.join('\n'),
      );
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const SuwayomiApiException('The server response did not contain GraphQL data.');
    }
    return data;
  }

  /// Confirms that the GraphQL endpoint is reachable and accepts queries.
  Future<void> checkConnection() async {
    await _query('query MangaKanConnectionCheck { __typename }');
  }

  Future<List<SuwayomiSource>> getSources() async {
    final data = await _query(r'''
      query MangaKanSources {
        sources {
          nodes {
            id
            name
            lang
            displayName
            supportsLatest
          }
        }
      }
    ''');
    final connection = data['sources'];
    final nodes = connection is Map ? connection['nodes'] : null;
    if (nodes is! List) return const [];
    return nodes
        .whereType<Map<String, dynamic>>()
        .map(SuwayomiSource.fromJson)
        .toList(growable: false);
  }

  Future<List<SuwayomiManga>> searchSource({
    required String sourceId,
    String query = '',
    int page = 1,
  }) async {
    final data = await _query(r'''
      mutation MangaKanSearch($sourceId: LongString!, $query: String!, $page: Int!) {
        fetchSourceManga(input: {
          source: $sourceId
          type: SEARCH
          page: $page
          query: $query
        }) {
          mangas {
            id
            title
            url
            sourceId
            thumbnailUrl
            inLibrary
            author
            artist
            description
            genre
          }
          hasNextPage
        }
      }
    ''', variables: {
      'sourceId': sourceId,
      'query': query,
      'page': page,
    });

    final result = data['fetchSourceManga'];
    final mangas = result is Map ? result['mangas'] : null;
    if (mangas is! List) return const [];
    return mangas
        .whereType<Map<String, dynamic>>()
        .map(SuwayomiManga.fromJson)
        .toList(growable: false);
  }

  Future<List<SuwayomiManga>> getLibrary() async {
    final data = await _query(r'''
      query MangaKanLibrary {
        mangas(condition: { inLibrary: true }) {
          nodes {
            id
            title
            url
            sourceId
            thumbnailUrl
            inLibrary
            author
            artist
            description
            genre
          }
        }
      }
    ''');
    final connection = data['mangas'];
    final nodes = connection is Map ? connection['nodes'] : null;
    if (nodes is! List) return const [];
    return nodes
        .whereType<Map<String, dynamic>>()
        .map(SuwayomiManga.fromJson)
        .toList(growable: false);
  }

  Future<SuwayomiManga> getManga(int mangaId) async {
    final data = await _query(r'''
      query MangaKanManga($id: Int!) {
        manga(id: $id) {
          id
          title
          url
          sourceId
          thumbnailUrl
          inLibrary
          author
          artist
          description
          genre
          chapters {
            nodes {
              id
              url
              name
              chapterNumber
              uploadDate
              isDownloaded
              pageCount
            }
          }
        }
      }
    ''', variables: {'id': mangaId});
    final manga = data['manga'];
    if (manga is! Map<String, dynamic>) {
      throw const SuwayomiApiException('This manga could not be found.');
    }
    return SuwayomiManga.fromJson(manga);
  }

  Future<List<String>> getChapterPages(int chapterId) async {
    final data = await _query(r'''
      mutation MangaKanChapterPages($chapterId: Int!) {
        fetchChapterPages(input: { chapterId: $chapterId }) {
          pages
        }
      }
    ''', variables: {'chapterId': chapterId});
    final result = data['fetchChapterPages'];
    final pages = result is Map ? result['pages'] : null;
    if (pages is! List) return const [];
    return pages.whereType<String>().map(_resolveServerPath).toList(growable: false);
  }

  String _resolveServerPath(String path) {
    final uri = Uri.tryParse(path);
    if (uri != null && uri.hasScheme) return uri.toString();
    return _baseUri.resolve(path).toString();
  }

  void close() => _client.close();
}

class SuwayomiSource {
  const SuwayomiSource({
    required this.id,
    required this.name,
    required this.language,
    required this.displayName,
    required this.supportsLatest,
  });

  final String id;
  final String name;
  final String language;
  final String displayName;
  final bool supportsLatest;

  factory SuwayomiSource.fromJson(Map<String, dynamic> json) => SuwayomiSource(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        language: json['lang']?.toString() ?? '',
        displayName: json['displayName']?.toString() ??
            json['name']?.toString() ??
            '',
        supportsLatest: json['supportsLatest'] == true,
      );
}

class SuwayomiManga {
  const SuwayomiManga({
    required this.id,
    required this.title,
    required this.url,
    required this.sourceId,
    this.thumbnailUrl,
    this.inLibrary = false,
    this.author,
    this.artist,
    this.description,
    this.genres = const [],
    this.chapters = const [],
  });

  final int id;
  final String title;
  final String url;
  final String sourceId;
  final String? thumbnailUrl;
  final bool inLibrary;
  final String? author;
  final String? artist;
  final String? description;
  final List<String> genres;
  final List<SuwayomiChapter> chapters;

  factory SuwayomiManga.fromJson(Map<String, dynamic> json) {
    final chapterConnection = json['chapters'];
    final chapterNodes =
        chapterConnection is Map ? chapterConnection['nodes'] : null;
    return SuwayomiManga(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: json['title']?.toString() ?? 'Untitled',
      url: json['url']?.toString() ?? '',
      sourceId: json['sourceId']?.toString() ?? '',
      thumbnailUrl: json['thumbnailUrl']?.toString(),
      inLibrary: json['inLibrary'] == true,
      author: json['author']?.toString(),
      artist: json['artist']?.toString(),
      description: json['description']?.toString(),
      genres: (json['genre'] as List?)
              ?.map((value) => value.toString())
              .toList(growable: false) ??
          const [],
      chapters: chapterNodes is List
          ? chapterNodes
              .whereType<Map<String, dynamic>>()
              .map(SuwayomiChapter.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

class SuwayomiChapter {
  const SuwayomiChapter({
    required this.id,
    required this.name,
    required this.url,
    this.chapterNumber,
    this.isDownloaded = false,
    this.pageCount = 0,
  });

  final int id;
  final String name;
  final String url;
  final double? chapterNumber;
  final bool isDownloaded;
  final int pageCount;

  factory SuwayomiChapter.fromJson(Map<String, dynamic> json) =>
      SuwayomiChapter(
        id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
        name: json['name']?.toString() ?? 'Chapter',
        url: json['url']?.toString() ?? '',
        chapterNumber: double.tryParse(
          json['chapterNumber']?.toString() ?? '',
        ),
        isDownloaded: json['isDownloaded'] == true,
        pageCount: int.tryParse(json['pageCount']?.toString() ?? '') ?? 0,
      );
}

class SuwayomiApiException implements Exception {
  const SuwayomiApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
