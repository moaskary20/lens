import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/widgets/upload_progress_meter.dart';

class VendorDeliveryPage extends StatefulWidget {
  const VendorDeliveryPage({
    super.key,
    required this.bookingId,
    required this.projectName,
  });

  final int bookingId;
  final String projectName;

  @override
  State<VendorDeliveryPage> createState() => _VendorDeliveryPageState();
}

class _VendorDeliveryPageState extends State<VendorDeliveryPage> {
  final List<_DeliveryFolder> _folders = [_DeliveryFolder()];
  bool _busy = false;
  double _uploadProgress = 0;

  int get _fileCount =>
      _folders.fold(0, (count, folder) => count + folder.files.length);

  Future<void> _nameFolder(_DeliveryFolder folder, {bool creating = false}) async {
    final controller = TextEditingController(text: folder.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1612),
        title: Text(
          LensLocalizations.text(creating ? 'New folder' : 'Folder name'),
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: LensLocalizations.text('e.g. Edited photos'),
            hintStyle: const TextStyle(color: LensColors.slate),
            counterStyle: const TextStyle(color: LensColors.slate),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(LensLocalizations.text('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(LensLocalizations.text('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null) {
      if (creating) {
        setState(() => _folders.remove(folder));
      }
      return;
    }
    setState(() => folder.name = name);
  }

  Future<void> _addFolder() async {
    final folder = _DeliveryFolder();
    setState(() => _folders.add(folder));
    await _nameFolder(folder, creating: true);
  }

  Future<void> _pickFiles(_DeliveryFolder folder) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty || !mounted) {
        return;
      }
      final tooLarge = result.files
          .where((file) => file.size > 50 * 1024 * 1024)
          .toList();
      if (tooLarge.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LensLocalizations.text('Each file must be 50 MB or smaller.'),
            ),
          ),
        );
        return;
      }
      setState(() {
        for (final file in result.files) {
          if (!folder.files.any(
            (selected) =>
                selected.name == file.name && selected.size == file.size,
          )) {
            folder.files.add(file);
          }
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LensLocalizations.text('Could not open the file picker.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _upload() async {
    if (_fileCount == 0 || _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _uploadProgress = 0;
    });
    try {
      final totalFiles = _fileCount;
      var completed = 0;
      for (final folder in _folders) {
        if (folder.files.isEmpty) {
          continue;
        }
        for (var start = 0; start < folder.files.length; start += 10) {
          final chunk = folder.files.skip(start).take(10).toList();
          final parts = <http.MultipartFile>[];
          for (var index = 0; index < chunk.length; index++) {
            final file = chunk[index];
            if (file.bytes != null) {
              parts.add(
                http.MultipartFile.fromBytes(
                  'files[$index]',
                  file.bytes!,
                  filename: file.name,
                ),
              );
            } else if (file.path != null) {
              parts.add(
                await http.MultipartFile.fromPath(
                  'files[$index]',
                  file.path!,
                  filename: file.name,
                ),
              );
            } else {
              throw StateError('Could not read ${file.name}.');
            }
          }
          final body = <String, dynamic>{};
          if (folder.name.trim().isNotEmpty) {
            body['folder'] = folder.name.trim();
          }
          var lastPercent = -1;
          await ApiClient().postForm(
            '/app/bookings/${widget.bookingId}/deliverables',
            body,
            files: parts,
            onProgress: (sent, total) {
              if (!mounted || total <= 0 || totalFiles == 0) {
                return;
              }
              final chunkShare = chunk.length / totalFiles;
              final value =
                  (completed / totalFiles) + (sent / total) * chunkShare;
              final percent = (value * 100).floor();
              if (percent == lastPercent) {
                return;
              }
              lastPercent = percent;
              setState(() => _uploadProgress = value.clamp(0, 1));
            },
          );
          completed += chunk.length;
          if (mounted) {
            setState(
              () => _uploadProgress = (completed / totalFiles).clamp(0, 1),
            );
          }
        }
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LensLocalizations.text('Files delivered to your client.'),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LensLocalizations.text(
                error.toString().replaceFirst('ApiException: ', ''),
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      appBar: AppBar(
        backgroundColor: LensColors.charcoal,
        foregroundColor: LensColors.cream,
        title: Text(LensLocalizations.text('Project delivery')),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.projectName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    LensLocalizations.text(
                      'Create a folder, name it, and upload the finished files. The same folders appear in admin.',
                    ),
                    style: TextStyle(color: LensColors.slate, height: 1.45),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                itemCount: _folders.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) => _folderCard(_folders[index]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _addFolder,
                      icon: const Icon(Icons.create_new_folder_outlined),
                      label: Text(LensLocalizations.text('New folder')),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_busy)
                    UploadProgressMeter(
                      key: const Key('delivery-upload-progress'),
                      progress: _uploadProgress,
                    ),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _busy || _fileCount == 0 ? null : _upload,
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        _busy
                            ? LensLocalizations.text(
                                'Uploading {percent}%',
                              ).replaceAll(
                                '{percent}',
                                '${(_uploadProgress * 100).clamp(0, 100).floor()}',
                              )
                            : LensLocalizations.text('Deliver'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderCard(_DeliveryFolder folder) {
    final named = folder.name.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF191A1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2D34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                named ? Icons.folder_rounded : Icons.folder_open_outlined,
                color: LensColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: _busy ? null : () => _nameFolder(folder),
                  child: Text(
                    named
                        ? folder.name
                        : LensLocalizations.text('Files (no folder)'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: LensLocalizations.text('Rename folder'),
                onPressed: _busy ? null : () => _nameFolder(folder),
                icon: const Icon(Icons.edit_outlined, color: LensColors.slate),
              ),
              if (_folders.length > 1)
                IconButton(
                  tooltip: LensLocalizations.text('Remove folder'),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _folders.remove(folder)),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: LensColors.slate,
                  ),
                ),
            ],
          ),
          if (folder.files.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
              child: Text(
                LensLocalizations.text('No files in this folder yet.'),
                style: const TextStyle(color: LensColors.slate, fontSize: 13),
              ),
            )
          else
            ...folder.files.asMap().entries.map((entry) {
              final file = entry.value;
              return Padding(
                padding: const EdgeInsets.only(top: 8, right: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.insert_drive_file_outlined,
                      color: LensColors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${(file.size / (1024 * 1024)).toStringAsFixed(1)} MB',
                      style: const TextStyle(
                        color: LensColors.slate,
                        fontSize: 12,
                      ),
                    ),
                    IconButton(
                      onPressed: _busy
                          ? null
                          : () => setState(
                              () => folder.files.removeAt(entry.key),
                            ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: LensColors.slate,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _busy ? null : () => _pickFiles(folder),
            icon: const Icon(Icons.add_rounded),
            label: Text(LensLocalizations.text('Add files to folder')),
          ),
        ],
      ),
    );
  }
}

class _DeliveryFolder {
  String name = '';
  final List<PlatformFile> files = [];
}
