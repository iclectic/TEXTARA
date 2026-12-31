import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:textara/core/constants/enums.dart';
import 'package:textara/core/errors/app_failure.dart';
import 'package:textara/domain/entities/annotation.dart';
import 'package:textara/presentation/providers/app_providers.dart';

/// Null indicates dismissal. A saved highlight can have no thread.
typedef SavedHighlight = ({String? threadId});

Future<SavedHighlight?> showAnnotationEditorSheet({
  required BuildContext context,
  required Highlight highlight,
}) {
  return showModalBottomSheet<SavedHighlight>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _AnnotationEditorSheet(highlight: highlight),
  );
}

class _AnnotationEditorSheet extends ConsumerStatefulWidget {
  final Highlight highlight;

  const _AnnotationEditorSheet({required this.highlight});

  @override
  ConsumerState<_AnnotationEditorSheet> createState() =>
      _AnnotationEditorSheetState();
}

class _AnnotationEditorSheetState
    extends ConsumerState<_AnnotationEditorSheet> {
  late HighlightColour _colour;
  final _noteController = TextEditingController();
  final _reflectionController = TextEditingController();
  final _newThreadTitleController = TextEditingController();
  String? _threadId;
  bool _createNewThread = false;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _colour = widget.highlight.colour;
  }

  @override
  void dispose() {
    _noteController.dispose();
    _reflectionController.dispose();
    _newThreadTitleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final note = _noteController.text.trim();
    final reflection = _reflectionController.text.trim();
    final title = _newThreadTitleController.text.trim();
    try {
      final threadId = await ref
          .read(highlightCommandsProvider)
          .save(
            widget.highlight.copyWith(
              colour: _colour,
              note: note.isEmpty ? null : note,
            ),
            threadId: _threadId,
            newThreadTitle: _createNewThread
                ? (title.isEmpty ? 'Idea from highlight' : title)
                : null,
            reflection: reflection.isEmpty ? null : reflection,
          );
      if (!mounted) return;
      final route = ModalRoute.of(context)!;
      if (route.isCurrent) {
        Navigator.of(context).pop((threadId: threadId));
      } else if (route.isActive) {
        // Another route may have opened while SQLite was writing.
        Navigator.of(context).removeRoute(route, (threadId: threadId));
      }
    } on PersistenceFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = error.message;
      });
    }
  }

  Color _swatch(HighlightColour colour) {
    switch (colour) {
      case HighlightColour.yellow:
        return const Color(0xFFFFF176);
      case HighlightColour.green:
        return const Color(0xFFA5D6A7);
      case HighlightColour.blue:
        return const Color(0xFF90CAF9);
      case HighlightColour.pink:
        return const Color(0xFFF48FB1);
      case HighlightColour.orange:
        return const Color(0xFFFFCC80);
      case HighlightColour.purple:
        return const Color(0xFFCE93D8);
      case HighlightColour.red:
        return const Color(0xFFEF9A9A);
      case HighlightColour.teal:
        return const Color(0xFF80CBC4);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AbsorbPointer(absorbing: _saving, child: _buildForm(context)),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final threads = ref.watch(ideaThreadsProvider);
    final choices = threads.valueOrNull ?? const [];

    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Save highlight',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '"${widget.highlight.selectedText}"',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Colour', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: HighlightColour.values.map((c) {
                  final selected = c == _colour;
                  return GestureDetector(
                    onTap: () => setState(() => _colour = c),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _swatch(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.dividerColor,
                          width: selected ? 3 : 1,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Create new Idea Thread'),
                value: _createNewThread,
                onChanged: (v) => setState(() {
                  _createNewThread = v;
                  if (v) _threadId = null;
                }),
              ),
              if (_createNewThread)
                TextField(
                  controller: _newThreadTitleController,
                  decoration: const InputDecoration(
                    labelText: 'Thread title',
                    border: OutlineInputBorder(),
                  ),
                )
              else if (threads.hasError)
                TextButton(
                  onPressed: () => ref.invalidate(ideaThreadsProvider),
                  child: const Text('Could not load threads. Retry loading'),
                )
              else if (threads.isLoading)
                const LinearProgressIndicator()
              else if (choices.isNotEmpty || _threadId != null)
                DropdownButtonFormField<String?>(
                  initialValue: _threadId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Add to Idea Thread',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None'),
                    ),
                    if (_threadId != null &&
                        !choices.any((t) => t.id == _threadId))
                      DropdownMenuItem<String?>(
                        value: _threadId,
                        enabled: false,
                        child: const Text('Thread unavailable'),
                      ),
                    ...choices.map(
                      (t) => DropdownMenuItem<String?>(
                        value: t.id,
                        child: Text(t.title, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _threadId = v),
                ),
              if (_createNewThread || _threadId != null) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _reflectionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Thread reflection (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (_saveError != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _saveError!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'Saving…'
                      : _saveError == null
                      ? 'Save'
                      : 'Retry',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
