import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/vendor_photos.dart';
import 'package:lens/features/bookings/approve_delivery_sheet.dart';
import 'package:lens/features/bookings/request_edit_page.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

class DeliverablesPage extends StatefulWidget {
  const DeliverablesPage({
    super.key,
    required this.bookingId,
    required this.projectName,
    this.vendorName = '',
    this.vendorRole = '',
    this.vendorPhoto,
    this.dateLabel = '',
    this.total = 0,
  });

  final int bookingId;
  final String projectName;
  final String vendorName;
  final String vendorRole;
  final String? vendorPhoto;
  final String dateLabel;
  final double total;

  @override
  State<DeliverablesPage> createState() => _DeliverablesPageState();
}

class _DeliverablesPageState extends State<DeliverablesPage> {
  static const _danger = Color(0xFFFF3B30);

  List<_Shot> _shots = [];
  int _index = 0;
  bool _loading = false;
  bool _downloading = false;
  bool _unlocked = false;
  bool _watermarked = true;
  bool _canRequestEdit = true;
  bool _canApprove = true;
  bool _canRefuse = true;
  String? _loadError;
  String? _status;
  String? _vendorName;
  String? _vendorRole;
  String? _vendorPhoto;
  String? _projectName;
  String? _dateLabel;
  double _total = 0;

  bool get _live => LensConfig.useNetwork && SessionStore.instance.isClient;
  bool get _protect => !_unlocked && _watermarked;
  _Shot get _current => _shots.isEmpty
      ? const _Shot(id: 0, name: 'File', version: 1)
      : _shots[_index.clamp(0, _shots.length - 1)];

  @override
  void initState() {
    super.initState();
    _vendorName = widget.vendorName;
    _vendorRole = widget.vendorRole;
    _vendorPhoto = widget.vendorPhoto;
    _projectName = widget.projectName;
    _dateLabel = widget.dateLabel;
    _total = widget.total;
    _load();
  }

  Future<void> _load() async {
    if (!_live) {
      setState(() {
        _shots = _demoShots();
        _loadError = null;
        _loading = false;
      });
      return;
    }
    if (widget.bookingId <= 0) {
      setState(() {
        _shots = [];
        _loadError = LensLocalizations.text('This booking is not available.');
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final payload = await ApiClient().getJson(
        '/app/bookings/${widget.bookingId}/deliverables',
      );
      if (!mounted) {
        return;
      }
      final preview = payload['preview'] is Map
          ? Map<String, dynamic>.from(payload['preview'] as Map)
          : const <String, dynamic>{};
      final files = (payload['deliverables'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => _Shot.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      setState(() {
        _unlocked =
            preview['downloads_unlocked'] == true ||
            payload['can_download'] == true ||
            payload['watermarked'] == false;
        _watermarked = payload['watermarked'] != false;
        _status = payload['status']?.toString();
        _canRequestEdit = payload['can_request_edit'] != false;
        _canApprove = payload['can_approve'] != false;
        _canRefuse = payload['can_refuse'] != false;
        _shots = files;
        _vendorName = payload['vendor_name']?.toString().isNotEmpty == true
            ? payload['vendor_name'].toString()
            : _vendorName;
        _vendorRole = payload['vendor_type']?.toString().isNotEmpty == true
            ? payload['vendor_type'].toString()
            : _vendorRole;
        _projectName = payload['project_name']?.toString().isNotEmpty == true
            ? payload['project_name'].toString()
            : _projectName;
        _vendorPhoto =
            _resolveUrl(payload['vendor_photo']?.toString()) ?? _vendorPhoto;
        _dateLabel = payload['date_label']?.toString().isNotEmpty == true
            ? payload['date_label'].toString()
            : _dateLabel;
        _total = payload['total'] is num
            ? (payload['total'] as num).toDouble()
            : double.tryParse('${payload['total']}') ?? _total;
        _index = files.isEmpty ? 0 : _index.clamp(0, files.length - 1);
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _shots = [];
        _loading = false;
        _loadError = error is ApiException
            ? error.message
            : LensLocalizations.text('Could not load project files.');
      });
    }
  }

  List<_Shot> _demoShots() {
    final pool = <String>[
      'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=1400&q=80',
      ...VendorPhotos.shots('food_stylist', 0),
    ];
    return List<_Shot>.generate(24, (index) {
      final n = (index + 1).toString().padLeft(2, '0');
      final video = index == 1;
      return _Shot(
        id: index + 1,
        name: video ? 'Highlight_Reel.mp4' : 'Pasta_Shot_$n.jpg',
        version: 1,
        url: pool[index % pool.length],
        kind: video ? 'video' : 'image',
        unlocked: false,
        watermarked: true,
      );
    });
  }

  String? _resolveUrl(String? url) {
    final raw = url?.trim();
    if (raw == null || raw.isEmpty || raw.toLowerCase() == 'null') {
      return null;
    }
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    final base = LensConfig.apiBaseUrl.replaceAll(RegExp(r'/api/?$'), '');
    if (raw.startsWith('/')) {
      return '$base$raw';
    }
    if (raw.startsWith('storage/')) {
      return '$base/$raw';
    }
    return '$base/storage/$raw';
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.black,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: LensColors.primary),
            )
          : Column(
              children: [
                Expanded(child: _gallery()),
                _fileName(),
                _creatorRow(),
                _actions(),
                SizedBox(height: bottom > 0 ? bottom : 10),
              ],
            ),
    );
  }

  Widget _gallery() {
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12, top + 6, 16, 8),
          child: Row(
            children: [
              _closeButton(),
              Expanded(
                child: Text(
                  LensLocalizations.text('Deliverables'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _shots.isEmpty ? '0' : '${_shots.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        if (_protect && _shots.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: _LockPill(),
          ),
        Expanded(
          child: _shots.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          LensLocalizations.text(
                            _loadError ?? 'Waiting for project files.',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF8E8B84),
                            height: 1.4,
                          ),
                        ),
                        if (_loadError != null) ...[
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: _load,
                            child: Text(LensLocalizations.text('Try again')),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : _folderGallery(),
        ),
      ],
    );
  }

  Widget _folderGallery() {
    final sections = <String, List<int>>{};
    for (var index = 0; index < _shots.length; index++) {
      final name = (_shots[index].folder ?? '').trim();
      sections.putIfAbsent(name, () => []).add(index);
    }
    final keys = sections.keys.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      itemCount: keys.length,
      itemBuilder: (context, sectionIndex) {
        final name = keys[sectionIndex];
        final indexes = sections[name]!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _folderSlider(
            title: name.isEmpty ? LensLocalizations.text('Files') : name,
            indexes: indexes,
            isFirst: sectionIndex == 0,
          ),
        );
      },
    );
  }

  Widget _folderSlider({
    required String title,
    required List<int> indexes,
    required bool isFirst,
  }) {
    var page = indexes.indexOf(_index);
    if (page < 0) {
      page = 0;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.folder_rounded, color: LensColors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            Text(
              '${page + 1} / ${indexes.length}',
              style: const TextStyle(color: Color(0xFF8E8B84)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 240,
          child: PageView.builder(
            key: isFirst ? const Key('deliverables-slider') : null,
            itemCount: indexes.length,
            onPageChanged: (itemIndex) {
              setState(() => _index = indexes[itemIndex]);
            },
            itemBuilder: (context, itemIndex) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _thumbnail(indexes[itemIndex]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _thumbnail(int index) {
    final shot = _shots[index];
    return Material(
      color: const Color(0xFF141210),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('deliverable-thumbnail-$index'),
        onTap: () => _openPhoto(index),
        child: Stack(
          fit: StackFit.expand,
          children: [
            shot.isVideo
                ? _DeliverableVideoStage(
                    url: _resolveUrl(shot.url),
                    fit: BoxFit.cover,
                    playable: false,
                    protected: _protect,
                    playKey: Key('deliverable-play-$index'),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      _photo(shot.url),
                      if (_protect) const _LensProtectedWatermark(),
                    ],
                  ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPhoto(int initialIndex) async {
    setState(() => _index = initialIndex);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _DeliverablePhotoViewer(
          shots: List<_Shot>.unmodifiable(_shots),
          initialIndex: initialIndex,
          protected: _protect,
          canDownload: _unlocked,
          resolveUrl: _resolveUrl,
          onDownload: _downloadCurrent,
          onPageChanged: (index) {
            if (mounted) {
              setState(() => _index = index);
            }
          },
        ),
      ),
    );
  }

  Widget _closeButton() {
    return Tooltip(
      message: LensLocalizations.text('Close'),
      child: Material(
        color: const Color(0xCC1A1A1A),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.of(context).pop(),
          child: const SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.close, color: Colors.white, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _photo(String? url, {BoxFit fit = BoxFit.cover}) {
    final resolved = _resolveUrl(url);
    if (!LensConfig.useNetwork || resolved == null) {
      return const ColoredBox(
        color: Color(0xFF141210),
        child: Center(
          child: Icon(Icons.image_outlined, color: Color(0xFF8E8B84), size: 48),
        ),
      );
    }
    return Image.network(
      resolved,
      fit: fit,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => const ColoredBox(
        color: Color(0xFF141210),
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: Color(0xFF8E8B84),
            size: 40,
          ),
        ),
      ),
    );
  }

  Widget _fileName() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        child: Text(
          _shots.isEmpty ? (_projectName ?? widget.projectName) : _current.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _creatorRow() {
    final name = (_vendorName ?? widget.vendorName).trim().isEmpty
        ? LensLocalizations.text('Creator')
        : (_vendorName ?? widget.vendorName);
    final session = (_projectName ?? widget.projectName).trim().isNotEmpty
        ? (_projectName ?? widget.projectName)
        : (_vendorRole ?? widget.vendorRole).trim();
    final date = (_dateLabel ?? widget.dateLabel).trim();
    final photo = _resolveUrl(_vendorPhoto ?? widget.vendorPhoto);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: LensColors.graphite,
            backgroundImage:
                LensConfig.useNetwork && photo != null && photo.isNotEmpty
                ? NetworkImage(photo)
                : null,
            child: LensConfig.useNetwork && photo != null && photo.isNotEmpty
                ? null
                : Text(
                    name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                if (session.isNotEmpty)
                  Text(
                    session,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF8E8B84),
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                LensLocalizations.text(
                  _shots.isEmpty
                      ? (_status ?? 'Pending')
                      : 'Version ${_current.version}',
                ),
                style: const TextStyle(
                  color: Color(0xFFB8B4AD),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (date.isNotEmpty)
                Text(
                  date,
                  style: const TextStyle(
                    color: Color(0xFF8E8B84),
                    fontSize: 13,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        children: [
          if (_unlocked && _shots.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: _pill(
                    key: const Key('download-all-files'),
                    label: _downloading ? 'Downloading…' : 'Download all files',
                    foreground: Colors.white,
                    background: LensColors.primary,
                    icon: Icons.download_rounded,
                    enabled: !_downloading,
                    onTap: _downloadAll,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _pill(
                    key: const Key('download-current-file'),
                    label: _downloading ? 'Downloading…' : 'Download this file',
                    foreground: Colors.white,
                    background: const Color(0xFF2A2A2A),
                    border: const Color(0xFF5A564E),
                    icon: Icons.file_download_outlined,
                    enabled: !_downloading,
                    onTap: _downloadCurrent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (_canApprove || _canRefuse || _canRequestEdit) ...[
            Row(
              children: [
                Expanded(
                  child: _pill(
                    label: 'Refuse',
                    foreground: Colors.white,
                    background: _danger,
                    icon: Icons.cancel,
                    enabled: _canRefuse,
                    onTap: _refuse,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: _pill(
                    label: 'Approve Delivery',
                    foreground: Colors.white,
                    background: LensColors.primary,
                    enabled: _canApprove,
                    onTap: _approve,
                    leading: const _ApproveMark(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _pill(
              label: 'Request Edit',
              foreground: LensColors.primary,
              background: Colors.transparent,
              border: LensColors.primary,
              icon: Icons.ios_share_rounded,
              enabled: _canRequestEdit,
              onTap: _requestEdit,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _downloadCurrent() => _downloadPath(
        '/app/bookings/${widget.bookingId}/deliverables/${_current.id}/download',
        fallbackName: _current.name,
        success: 'File downloaded.',
      );

  Future<void> _downloadAll() => _downloadPath(
        '/app/bookings/${widget.bookingId}/deliverables/download-all',
        fallbackName: '${_projectName ?? widget.projectName}-files.zip',
        success: 'All files downloaded.',
      );

  Future<void> _downloadPath(
    String path, {
    required String fallbackName,
    required String success,
  }) async {
    if (!_unlocked) {
      _toast(
        LensLocalizations.text(
          'Downloads are available after you approve delivery.',
        ),
      );
      return;
    }
    if (_shots.isEmpty) {
      return;
    }
    if (!_live) {
      _toast(LensLocalizations.text(success));
      return;
    }
    if (_downloading) {
      return;
    }
    setState(() => _downloading = true);
    try {
      final file = await ApiClient().getFile(path);
      final name = _safeFileName(
        file.filename == 'download' ? fallbackName : file.filename,
      );
      final dir = await getTemporaryDirectory();
      final saved = File('${dir.path}/$name');
      await saved.writeAsBytes(file.bytes, flush: true);
      await OpenFilex.open(saved.path);
      if (mounted) {
        _toast(LensLocalizations.text(success));
      }
    } catch (error) {
      if (mounted) {
        _toast(
          error is ApiException
              ? error.message
              : LensLocalizations.text('Could not download this file.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return cleaned.isEmpty ? 'download' : cleaned;
  }

  Widget _pill({
    Key? key,
    required String label,
    required Color foreground,
    required Color background,
    required VoidCallback onTap,
    IconData? icon,
    Widget? leading,
    Color? border,
    bool enabled = true,
  }) {
    final fg = enabled ? foreground : foreground.withValues(alpha: 0.45);
    final bg = enabled ? background : background.withValues(alpha: 0.45);
    final side = border ?? background;
    return ConstrainedBox(
      key: key,
      constraints: const BoxConstraints(minHeight: 52),
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(
            color: enabled ? side : side.withValues(alpha: 0.45),
            width: 1.6,
          ),
        ),
        child: InkWell(
          onTap: enabled
              ? onTap
              : () => _toast(
                  LensLocalizations.text(
                    'This action is not available for the current delivery status.',
                  ),
                ),
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                leading ?? Icon(icon, color: fg, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    LensLocalizations.text(label),
                    maxLines: 2,
                    softWrap: true,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestEdit() async {
    if (!_canRequestEdit) {
      _toast(
        LensLocalizations.text(
          'You can request edits after the creator delivers files.',
        ),
      );
      return;
    }
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RequestEditPage(
          bookingId: widget.bookingId,
          fileName: _current.name,
          fileUrl: _current.url,
          vendorName: _vendorName ?? widget.vendorName,
          vendorRole: _vendorRole ?? widget.vendorRole,
          projectName: _projectName ?? widget.projectName,
        ),
      ),
    );
    if (sent == true && mounted) {
      await _load();
    }
  }

  Future<void> _refuse() async {
    if (!_canRefuse) {
      _toast(
        LensLocalizations.text(
          'You can refuse only after files are delivered.',
        ),
      );
      return;
    }
    final name = (_vendorName ?? widget.vendorName).trim().isEmpty
        ? 'this creator'
        : (_vendorName ?? widget.vendorName);
    final reason = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (dialogContext) => _RefuseConfirm(vendorName: name),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) {
      return;
    }
    final success = await _post(
      '/app/bookings/${widget.bookingId}/refuse',
      {'reason': reason.trim()},
      LensLocalizations.text(
        'Delivery refused. Admin will review the complaint.',
      ),
    );
    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _approve() async {
    if (!_canApprove) {
      _toast(LensLocalizations.text('Approve is available after delivery.'));
      return;
    }
    final ok = await showApproveDeliverySheet(
      context,
      vendorName: _vendorName ?? widget.vendorName,
      vendorRole: _vendorRole ?? widget.vendorRole,
      vendorPhoto: _resolveUrl(_vendorPhoto ?? widget.vendorPhoto),
      projectName: _projectName ?? widget.projectName,
      total: _total > 0 ? _total : widget.total,
    );
    if (!ok || !mounted) {
      return;
    }
    final result = await _postPayload(
      '/app/bookings/${widget.bookingId}/approve',
      const {},
      LensLocalizations.text('Delivery approved. Files are unlocked.'),
    );
    if (!result.success || !mounted) {
      return;
    }
    setState(() {
      _unlocked = result.payload?['downloads_unlocked'] != false;
      _watermarked = result.payload?['watermarked'] == true;
      _canApprove = false;
      _canRefuse = false;
      _canRequestEdit = false;
      _status = result.payload?['status']?.toString() ?? 'approved';
    });
    await _load();
  }

  Future<({bool success, Map<String, dynamic>? payload})> _postPayload(
    String path,
    Map<String, dynamic> body,
    String fallback,
  ) async {
    var message = fallback;
    var success = !_live;
    Map<String, dynamic>? payload;
    if (_live) {
      try {
        payload = await ApiClient().postJson(path, body);
        message = LensLocalizations.text(
          payload['message']?.toString() ?? fallback,
        );
        success = true;
      } catch (error) {
        message = error is ApiException
            ? error.message
            : LensLocalizations.text('Could not update this booking.');
        success = false;
      }
    }
    if (mounted) {
      _toast(message);
    }
    return (success: success, payload: payload);
  }

  Future<bool> _post(
    String path,
    Map<String, dynamic> body,
    String fallback,
  ) async {
    final result = await _postPayload(path, body, fallback);
    return result.success;
  }

  void _toast(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(LensLocalizations.text(message))));
  }
}

class _DeliverablePhotoViewer extends StatefulWidget {
  const _DeliverablePhotoViewer({
    required this.shots,
    required this.initialIndex,
    required this.protected,
    required this.canDownload,
    required this.resolveUrl,
    required this.onDownload,
    required this.onPageChanged,
  });

  final List<_Shot> shots;
  final int initialIndex;
  final bool protected;
  final bool canDownload;
  final String? Function(String?) resolveUrl;
  final Future<void> Function() onDownload;
  final ValueChanged<int> onPageChanged;

  @override
  State<_DeliverablePhotoViewer> createState() =>
      _DeliverablePhotoViewerState();
}

class _DeliverablePhotoViewerState extends State<_DeliverablePhotoViewer> {
  late final PageController _pages;
  late int _index;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pages = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.shots.length,
            onPageChanged: (index) {
              setState(() => _index = index);
              widget.onPageChanged(index);
            },
            itemBuilder: (context, index) {
              final shot = widget.shots[index];
              if (shot.isVideo) {
                return _DeliverableVideoStage(
                  url: widget.resolveUrl(shot.url),
                  fit: BoxFit.contain,
                  playable: true,
                  autoplay: true,
                  protected: widget.protected,
                  playKey: const Key('deliverable-video-play'),
                );
              }
              return Stack(
                fit: StackFit.expand,
                children: [
                  InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: Center(child: _photo(shot.url)),
                  ),
                  if (widget.protected) const _LensProtectedWatermark(),
                ],
              );
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: LensLocalizations.text('Close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.shots[_index].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (widget.canDownload)
                      IconButton(
                        key: const Key('download-viewer-file'),
                        tooltip: LensLocalizations.text('Download this file'),
                        onPressed: _busy
                            ? null
                            : () async {
                                setState(() => _busy = true);
                                try {
                                  await widget.onDownload();
                                } finally {
                                  if (mounted) {
                                    setState(() => _busy = false);
                                  }
                                }
                              },
                        icon: Icon(
                          _busy
                              ? Icons.hourglass_top_rounded
                              : Icons.download_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(
                          '${_index + 1} / ${widget.shots.length}',
                          style: const TextStyle(
                            color: Color(0xFFB0ABA3),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.protected)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottom > 0 ? 12 : 22),
                  child: const _LockPill(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _photo(String? url) {
    final resolved = widget.resolveUrl(url);
    if (!LensConfig.useNetwork || resolved == null) {
      return const Icon(
        Icons.image_outlined,
        color: Color(0xFF8E8B84),
        size: 64,
      );
    }

    return Image.network(
      resolved,
      fit: BoxFit.contain,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.broken_image_outlined,
        color: Color(0xFF8E8B84),
        size: 48,
      ),
    );
  }
}

class _ApproveMark extends StatelessWidget {
  const _ApproveMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: const BoxDecoration(
        color: Color(0xFF1A1208),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.check_rounded, color: Colors.white, size: 12),
    );
  }
}

class _LockPill extends StatelessWidget {
  const _LockPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xE61A1A1A),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, color: Colors.white, size: 16),
          SizedBox(width: 8),
          Text(
            LensLocalizations.text('Available after approval'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _LensProtectedWatermark extends StatelessWidget {
  const _LensProtectedWatermark();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: ClipRect(
        child: CustomPaint(
          painter: _WatermarkPainter(),
          child: SizedBox.expand(),
        ),
      ),
    );
  }
}

class _WatermarkPainter extends CustomPainter {
  const _WatermarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cellW = 118.0;
    const cellH = 86.0;
    const lens = TextStyle(
      color: Color(0x6BFFFFFF),
      fontSize: 26,
      fontWeight: FontWeight.w400,
      height: 1,
      fontStyle: FontStyle.italic,
    );
    const protectedStyle = TextStyle(
      color: Color(0x6BFFFFFF),
      fontSize: 9,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.8,
      height: 1,
    );

    // Keep tiles inside the photo stage — never bleed into filename / actions.
    canvas.clipRect(Offset.zero & size);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.06);
    canvas.translate(-size.width / 2 - 50, -size.height / 2 - 40);

    for (var y = 0.0; y < size.height + 160; y += cellH) {
      for (var x = 0.0; x < size.width + 160; x += cellW) {
        final lensPaint = TextPainter(
          text: const TextSpan(text: 'lens', style: lens),
          textDirection: TextDirection.ltr,
        )..layout();
        final markPaint = TextPainter(
          text: const TextSpan(text: 'PROTECTED', style: protectedStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        lensPaint.paint(canvas, Offset(x + (cellW - lensPaint.width) / 2, y));
        markPaint.paint(
          canvas,
          Offset(x + (cellW - markPaint.width) / 2, y + 30),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RefuseConfirm extends StatefulWidget {
  const _RefuseConfirm({required this.vendorName});

  final String vendorName;

  @override
  State<_RefuseConfirm> createState() => _RefuseConfirmState();
}

class _RefuseConfirmState extends State<_RefuseConfirm> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reason.text.trim();
    if (text.isEmpty) {
      setState(
        () => _error = LensLocalizations.text('Add a reason before refusing.'),
      );
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 20),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(28),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: Color(0xFF2A1214),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  color: Color(0xFFFF3B30),
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                LensLocalizations.text(
                  'Are you sure you want to refuse this project?',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                LensLocalizations.text(
                  'This will decline the project from ${widget.vendorName}. You can\'t undo this action.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E8B84),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _reason,
                maxLines: 3,
                maxLength: 2000,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) {
                  if (_error != null) {
                    setState(() => _error = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: LensLocalizations.text(
                    'Why are you refusing this delivery?',
                  ),
                  hintStyle: const TextStyle(color: Color(0xFF8E8B84)),
                  counterText: '',
                  filled: true,
                  fillColor: const Color(0xFF1C1C1C),
                  errorText: _error,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF3A3A3E)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF3A3A3E)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFFF3B30)),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFF3A3A3E)),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          LensLocalizations.text('Cancel'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF3B30),
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          LensLocalizations.text('Refuse'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Shot {
  const _Shot({
    required this.id,
    required this.name,
    required this.version,
    this.url,
    this.folder,
    this.kind,
    this.unlocked = false,
    this.watermarked = true,
  });

  factory _Shot.fromJson(Map<String, dynamic> json) {
    return _Shot(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? 'File',
      version: json['version'] is int
          ? json['version'] as int
          : int.tryParse('${json['version']}') ?? 1,
      url: json['url']?.toString(),
      folder: json['folder']?.toString(),
      kind: json['kind']?.toString(),
      unlocked: json['unlocked'] == true,
      watermarked: json['watermarked'] != false,
    );
  }

  final int id;
  final String name;
  final int version;
  final String? url;
  final String? folder;
  final String? kind;
  final bool unlocked;
  final bool watermarked;

  bool get isVideo {
    if (kind == 'video') {
      return true;
    }
    final haystack = '${name.toLowerCase()} ${(url ?? '').toLowerCase()}';
    return [
      '.mp4',
      '.mov',
      '.m4v',
      '.webm',
      '.avi',
      '.mkv',
    ].any(haystack.contains);
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white70, width: 1.4),
        ),
        child: const Icon(
          Icons.play_arrow_rounded,
          color: Colors.white,
          size: 40,
        ),
      ),
    );
  }
}

class _DeliverableVideoStage extends StatefulWidget {
  const _DeliverableVideoStage({
    required this.url,
    required this.fit,
    required this.playable,
    this.protected = false,
    this.autoplay = false,
    this.playKey,
  });

  final String? url;
  final BoxFit fit;
  final bool playable;
  final bool protected;
  final bool autoplay;
  final Key? playKey;

  @override
  State<_DeliverableVideoStage> createState() => _DeliverableVideoStageState();
}

class _DeliverableVideoStageState extends State<_DeliverableVideoStage> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant _DeliverableVideoStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.removeListener(_tick);
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _failed = false;
      _init();
    }
  }

  Future<void> _init() async {
    final url = widget.url;
    if (!LensConfig.useNetwork || url == null || url.isEmpty) {
      return;
    }
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _controller = controller;
      controller.addListener(_tick);
      await controller.initialize();
      await controller.setVolume(widget.playable ? 1 : 0);
      if (widget.autoplay && widget.playable) {
        await controller.play();
      }
      if (!mounted) {
        return;
      }
      setState(() => _ready = true);
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  void _tick() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_tick);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final controller = _controller;
    if (!widget.playable || controller == null || !_ready) {
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    Widget frame;
    if (_failed) {
      frame = const ColoredBox(
        color: Color(0xFF141210),
        child: Center(
          child: Icon(Icons.videocam_off_outlined, color: Color(0xFF8E8B84), size: 40),
        ),
      );
    } else if (_ready && controller != null) {
      frame = SizedBox.expand(
        child: FittedBox(
          fit: widget.fit,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: controller.value.size.width == 0
                ? 16
                : controller.value.size.width,
            height: controller.value.size.height == 0
                ? 9
                : controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
      );
    } else {
      frame = ColoredBox(
        color: const Color(0xFF141210),
        child: Center(
          child: LensConfig.useNetwork && widget.url != null
              ? const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    color: LensColors.primary,
                    strokeWidth: 2,
                  ),
                )
              : const Icon(
                  Icons.videocam_rounded,
                  color: Color(0xFF8E8B84),
                  size: 40,
                ),
        ),
      );
    }

    final playing = controller?.value.isPlaying == true;
    return GestureDetector(
      onTap: widget.playable ? _toggle : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          frame,
          if (widget.protected) const _LensProtectedWatermark(),
          if (!playing)
            IgnorePointer(child: _PlayBadge(key: widget.playKey)),
        ],
      ),
    );
  }
}
