import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/constants.dart';
import 'package:retentio/extensions/context_extension.dart';
import 'package:retentio/features/contributions/submit_imported_fact_edit.dart';
import 'package:retentio/widgets/app_toast.dart';
import 'package:retentio/features/tags/tag_manager_cubit.dart';
import 'package:retentio/features/tags/widgets/tag_edit_row.dart';
import 'package:retentio/features/tags/widgets/tag_picker_sheet.dart';
import 'package:retentio/l10n/app_localizations.dart';
import 'package:retentio/mixins/delayed_init_mixin.dart';
import 'package:retentio/models/deck.dart';
import 'package:retentio/models/fact.dart';
import 'package:retentio/models/tag.dart';
import 'package:retentio/screen/decks/widgets/deck_columns_preview.dart';
import 'package:retentio/screen/decks/widgets/field_tag_chip.dart';
import 'package:retentio/screen/decks/bloc/deck_create_cubit.dart';
import 'package:retentio/screen/decks/bloc/deck_list_cubit.dart';
import 'package:retentio/screen/decks/deck_text_styles.dart';
import 'package:retentio/services/apis/deck_service.dart';
import 'package:retentio/services/apis/tag_service.dart';
import 'package:retentio/widgets/app_button.dart';
import 'package:retentio/widgets/app_icon_button.dart';
import 'package:retentio/widgets/app_input.dart';
import 'package:retentio/widgets/number_stepper.dart';
import 'deck_loading_state.dart';

/// Where the rate sits in [_DeckCreateState._form].
const int _kRateInForm = 2;
const double _kDeckCreateFieldLabelTopPadding = 8;
const double _kDeckCreateFieldLabelBottomPadding = 4;
const BoxConstraints _kDeckCreateSuffixConstraints = BoxConstraints(
  minWidth: 52,
  maxWidth: 52,
  minHeight: kTextFieldHeight,
  maxHeight: kTextFieldHeight,
);

class DeckCreate extends StatefulWidget {
  const DeckCreate({super.key, this.deck});

  final Deck? deck;

  @override
  State createState() => _DeckCreateState();
}

class _DeckCreateState extends State<DeckCreate> with DelayedInitMixin {
  /// Two empty column headers by default when creating a deck.
  static const List<String> _defaultNewDeckFields = ['', ''];
  late List<TextEditingController> _fieldControllers;
  late List<FocusNode> _fieldFocusNodes;

  /// Match tags, one per column by position: a PATCH only relabels columns, so a
  /// column's tag stays with its position and data.
  late List<TextEditingController> _fieldTagControllers;

  /// An edit that leaves the tags and the column count alone omits them, so an
  /// editor opened earlier cannot overwrite tags saved from another session.
  bool _tagsUnchanged(List<String> tags) {
    final deck = widget.deck;
    final columns = _committedFields?.length ?? deck?.fields.length;
    if (deck == null || tags.length != columns) return false;
    final committed = _committedTags ?? deck.fieldTags;
    final saved = [
      for (var i = 0; i < tags.length; i++)
        i < committed.length ? committed[i] : '',
    ];
    return listEquals(tags.map((t) => t.trim().toLowerCase()).toList(), saved);
  }

  /// What the last successful PATCH stored: a later step can still fail and
  /// leave the editor open for another save.
  List<String>? _committedFields;
  List<String>? _committedTags;

  late final FocusNode _deckNameFocusNode;

  // ── tag state ────────────────────────────────────────────
  /// Tag IDs stored on the deck: those it opened with, then each saved change.
  Set<String> _originalTagIds = {};

  /// What an import's author already has or was sent, with the note, so that
  /// saving again after a half-failed save sends nothing twice.
  Set<String> _suggestedTagIds = {};
  (String, String?)? _suggestedDescription;
  List<String?>? _suggestedColumns;

  /// Tag IDs currently selected by the user.
  Set<String> _selectedTagIds = {};

  /// Full Tag objects for the selected IDs (for display).
  List<Tag> _selectedTags = [];
  String? _submitError;

  /// The deck's first facts, shown in the preview (edit mode only).
  List<Fact> _previewFacts = const [];

  /// True from a Save tap until its save and import suggestions finish.
  bool _saving = false;

  /// The form as it opened, to tell whether closing would lose changes.
  List<String>? _initialForm;

  /// Set once the deck itself is stored, even if a later step then fails, with
  /// what closing hands back.
  bool _stored = false;
  (String, String, List<String>, List<String>, int)? _storedDeck;

  /// Optional note sent with an import's suggestions to the author.
  final _noteController = TextEditingController();

  String? get _note {
    final note = _noteController.text.trim();
    return note.isEmpty ? null : note;
  }

  @override
  void initState() {
    super.initState();
    _deckNameFocusNode = FocusNode();
    _deckNameFocusNode.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    _fieldControllers = [
      for (final t in _defaultNewDeckFields) TextEditingController(text: t),
    ];
    _fieldFocusNodes = [
      for (var i = 0; i < _defaultNewDeckFields.length; i++)
        _createFieldFocusNode(),
    ];
    _fieldTagControllers = [
      for (final _ in _defaultNewDeckFields) TextEditingController(),
    ];
  }

  @override
  void dispose() {
    _deckNameFocusNode.dispose();
    _noteController.dispose();
    for (final c in _fieldControllers) {
      c.dispose();
    }
    for (final n in _fieldFocusNodes) {
      n.dispose();
    }
    for (final c in _fieldTagControllers) {
      c.dispose();
    }
    super.dispose();
  }

  FocusNode _createFieldFocusNode() {
    final node = FocusNode();
    node.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    return node;
  }

  void _resetFieldControllers(
    List<String> texts, [
    List<String> tags = const [],
  ]) {
    for (final c in _fieldTagControllers) {
      c.dispose();
    }
    _fieldTagControllers = [
      for (var i = 0; i < texts.length; i++)
        TextEditingController(text: i < tags.length ? tags[i] : ''),
    ];
    for (final c in _fieldControllers) {
      c.dispose();
    }
    for (final n in _fieldFocusNodes) {
      n.dispose();
    }
    _fieldControllers = [for (final t in texts) TextEditingController(text: t)];
    _fieldFocusNodes = [for (final _ in texts) _createFieldFocusNode()];
  }

  void _addField() {
    setState(() {
      _fieldControllers.add(TextEditingController());
      _fieldFocusNodes.add(_createFieldFocusNode());
      _fieldTagControllers.add(TextEditingController());
    });
  }

  TagManagerCubit? _maybeTagManager() {
    try {
      return context.read<TagManagerCubit>();
    } catch (_) {
      return null;
    }
  }

  @override
  void afterFirstLayout() {
    final createCubit = context.read<DeckCreateCubit>();
    if (widget.deck != null) {
      createCubit.setMode(
        name: widget.deck!.name,
        rate: widget.deck!.rate,
        description: widget.deck!.description,
        cardType: DeckCardType.edit,
        deckId: widget.deck!.id,
        isImported: widget.deck!.isImported,
      );
      _resetFieldControllers(widget.deck!.fields, widget.deck!.fieldTags);
      _loadExistingTags(widget.deck!.id);
      _loadPreviewFacts(widget.deck!.id);
    } else {
      createCubit.setMode(
        name: '',
        rate: kDeckEditorRateDefault,
        cardType: DeckCardType.add,
        deckId: '',
      );
      _resetFieldControllers(_defaultNewDeckFields);
    }
    _initialForm = _form();
    // Load the user's full tag list so the picker has data.
    final tagManager = _maybeTagManager();
    if (tagManager == null) {
      setState(() {});
      return;
    }
    if (tagManager.state.status == TagManagerStatus.initial) {
      tagManager.loadTags();
    }
    setState(() {});
  }

  /// For edit mode: load the deck's current tags so we can show + diff them.
  Future<void> _loadExistingTags(String deckId) async {
    try {
      final existing = await TagService.of.getDeckTags(deckId);
      // Once a save stored the deck, its tag changes may already be in here.
      if (!mounted || _stored) return;
      final ids = existing.map((t) => t.id).toSet();
      setState(() {
        _selectedTags = existing;
        _selectedTagIds = ids;
        _originalTagIds = Set.of(ids); // snapshot for diff on save
        _suggestedTagIds = Set.of(ids);
      });
    } catch (_) {
      // Non-fatal: tag section will just start empty.
    }
  }

  Future<void> _loadPreviewFacts(String deckId) async {
    try {
      final facts = await DeckService.of.getFirstFacts(
        deckId,
        limit: DeckColumnsPreview.rowCount,
      );
      if (!mounted) return;
      setState(() => _previewFacts = facts);
    } catch (_) {
      // Non-fatal: the preview keeps its blank rows.
    }
  }

  /// Everything typed or picked except the deck's tags, which load later.
  List<String> _form() {
    final cubit = context.read<DeckCreateCubit>();
    return [
      cubit.nameController.text,
      cubit.descriptionController.text,
      '${cubit.state.rate}',
      _noteController.text,
      for (final c in _fieldControllers) c.text,
      for (final c in _fieldTagControllers) c.text,
    ];
  }

  bool get _hasChanges =>
      !listEquals(_form(), _initialForm ?? _form()) ||
      !setEquals(_selectedTagIds, _originalTagIds);

  /// Closes the editor, asking first when that would lose changes. A running
  /// save closes it when done.
  Future<void> _close() async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    final deckListCubit = context.read<DeckListCubit>();
    if (_hasChanges) {
      final loc = AppLocalizations.of(context)!;
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(loc.discardChangesTitle),
          actions: [
            AppButton(
              label: loc.keepEditing,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              variant: AppButtonVariant.ghost,
            ),
            AppButton(
              label: loc.discardChangesConfirm,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              variant: AppButtonVariant.danger,
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (_stored) deckListCubit.onRefresh();
    final deck = widget.deck;
    if (_stored && deck != null && deck.isImported) {
      // Tags stored before another one failed; a failed send stays in the outbox.
      final allTags = context.read<TagManagerCubit>().state.tags;
      unawaited(_proposeTags(deck.id, allTags, note: _note).catchError((_) {}));
    }
    navigator.pop(_storedDeck);
  }

  /// Opens the tag picker and applies the returned selection.
  Future<void> _openTagPicker() async {
    final tagManager = _maybeTagManager();
    if (tagManager == null) return;

    final result = await showTagPickerSheet(
      context,
      selectedIds: _selectedTagIds,
    );
    if (result == null || !mounted) return;

    // Resolve full Tag objects from the manager's list.
    final allTags = tagManager.state.tags;
    final resolved = result
        .map(
          (id) => allTags.firstWhere(
            (t) => t.id == id,
            orElse: () => Tag(id: id, name: id, description: ''),
          ),
        )
        .toList();

    setState(() {
      _selectedTagIds = result;
      _selectedTags = resolved;
    });
  }

  /// After a successful save, syncs selected tags with the deck (diff-based).
  Future<void> _syncTags(String deckId, {String? note}) async {
    final toAdd = _selectedTagIds.difference(_originalTagIds);
    final toRemove = _originalTagIds.difference(_selectedTagIds);
    final allTags = context.read<TagManagerCubit>().state.tags;
    // Waits for every change, even when one fails.
    await Future.wait([
      for (final id in toAdd)
        TagService.of
            .addTagToDeck(deckId, id)
            .then((_) => _originalTagIds.add(id)),
      for (final id in toRemove)
        TagService.of
            .removeTagFromDeck(deckId, id)
            .then((_) => _originalTagIds.remove(id)),
    ]);
    // Sent whole once all are stored: a second suggestion would replace the
    // first on the server, not add to it.
    if (widget.deck?.isImported == true) {
      await _proposeTags(deckId, allTags, note: note);
    }
  }

  /// Tag changes on an import go to the author right away, like fact edits.
  Future<void> _proposeTags(
    String deckId,
    List<Tag> allTags, {
    String? note,
  }) async {
    final stored = Set.of(_originalTagIds);
    final toAdd = stored.difference(_suggestedTagIds);
    final toRemove = _suggestedTagIds.difference(stored);
    if (toAdd.isEmpty && toRemove.isEmpty) return;

    String nameFor(String id) =>
        Tag.nameForId(id, selected: _selectedTags, managerTags: allTags);

    final sent = await submitImportedDeckTagsContribution(
      importDeckId: deckId,
      addTags: toAdd.map(nameFor).toList(),
      removeTags: toRemove.map(nameFor).toList(),
      message: note,
    );
    if (sent) _suggestedTagIds = stored;
    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    sent
        ? AppToast.success(context, loc.deckTagsSentToAuthor)
        : AppToast.warning(context, loc.deckTagsSavedUnsent);
  }

  /// Imports can't PATCH the description; a change goes to the author instead.
  Future<void> _proposeDescription(
    String deckId,
    String text, {
    String? note,
  }) async {
    final original = widget.deck?.description.trim() ?? '';
    final proposed = text.trim();
    final suggestion = (proposed, note);
    if (proposed == original || suggestion == _suggestedDescription) return;
    if (proposed.isEmpty) {
      if (!mounted) return;
      AppToast.warning(
        context,
        AppLocalizations.of(context)!.deckEditorDescriptionRequired,
      );
      return;
    }
    final sent = await submitImportedDescriptionContribution(
      importDeckId: deckId,
      proposedDescription: proposed,
      message: note,
    );
    if (sent) _suggestedDescription = suggestion;
    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    sent
        ? AppToast.success(context, loc.deckDescriptionSentToAuthor)
        : AppToast.warning(context, loc.deckDescriptionSavedUnsent);
  }

  /// Imports can't PATCH field names; renamed labels go to the author instead.
  Future<void> _proposeFieldRename(
    String deckId,
    List<String> fieldNames,
    List<String> fieldTags, {
    String? note,
  }) async {
    final original = normalizeDeckFieldNames(widget.deck?.fields ?? const []);
    final proposed = normalizeDeckFieldNames(fieldNames);
    final tags = _tagsUnchanged(fieldTags)
        ? null
        : [for (final t in fieldTags) t.trim().toLowerCase()];
    if (listEquals(proposed, original) && tags == null) return;
    final columns = [...proposed, ...?tags, note];
    if (listEquals(columns, _suggestedColumns)) return;
    final sent = await submitImportedFieldRenameContribution(
      importDeckId: deckId,
      proposedFields: proposed,
      proposedFieldTags: tags,
      publishedFields: original,
      publishedFieldTags: [
        for (var i = 0; i < original.length; i++)
          i < widget.deck!.fieldTags.length ? widget.deck!.fieldTags[i] : '',
      ],
      message: note,
    );
    if (sent) _suggestedColumns = columns;
    if (!mounted) return;
    final loc = AppLocalizations.of(context)!;
    sent
        ? AppToast.success(context, loc.deckFieldNamesSentToAuthor)
        : AppToast.warning(context, loc.deckFieldNamesSavedUnsent);
  }

  /// Blocks further Save taps while [save] runs, so overlapping saves can't
  /// stage the same suggestion twice.
  Future<void> _runSave(Future<void> Function() save) async {
    setState(() => _saving = true);
    try {
      await save();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rate = context.select((DeckCreateCubit cubit) => cubit.state.rate);
    final isImported = context.select(
      (DeckCreateCubit cubit) => cubit.state.isImported,
    );
    final createCubit = context.read<DeckCreateCubit>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // AppInput for deck name.
          AppInput(
            controller: createCubit.nameController,
            focusNode: _deckNameFocusNode,
            hint: context.loc.createInputDeckName,
            textAlign: TextAlign.center,
            enabled: !isImported,
            onChanged: (_) {
              if (_submitError != null) {
                setState(() => _submitError = null);
              }
            },
          ),
          const SizedBox(height: 14),

          // ── Tags section ──────────────────────────────────
          TagEditRow(
            selectedTags: _selectedTags,
            onRemove: (tagId) {
              setState(() {
                _selectedTagIds.remove(tagId);
                _selectedTags.removeWhere((t) => t.id == tagId);
              });
            },
            onPickTags: _openTagPicker,
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.cardsPerDay,
                      style: DeckTextStyles.rateLabel(theme),
                    ),
                    Text(
                      loc.newCardEveryMinutes(((86400 / rate) / 60).toInt()),
                      style: DeckTextStyles.rateHint(theme),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              NumberStepper(
                value: rate,
                min: kDeckEditorRateMin,
                max: kDeckEditorRateMax,
                onChanged: createCubit.changeRate,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // TextFields for deck fields. Columns keep their order: a PATCH only
          // relabels them, so moving a header would not move its data.
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isImported)
                ...List.generate(_fieldControllers.length, (i) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          4,
                          _kDeckCreateFieldLabelTopPadding,
                          4,
                          _kDeckCreateFieldLabelBottomPadding,
                        ),
                        child: Text(
                          loc.addFactFieldFallback(i + 1),
                          style: DeckTextStyles.fieldLabel(theme),
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Name and tag only suggest a change; an import keeps the
                      // author's field count and order.
                      Row(
                        children: [
                          Expanded(
                            child: AppInput(
                              controller: _fieldControllers[i],
                              style: DeckTextStyles.fieldInput(theme),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FieldTagChip(
                            controller: _fieldTagControllers[i],
                            enabled: !_saving,
                          ),
                        ],
                      ),
                    ],
                  );
                })
              else ...[
                ...List.generate(_fieldControllers.length, (i) {
                  // An edit only relabels columns and leaves every fact's entries where
                  // they are, so only the last column can go without mislabelling data.
                  final canRemove =
                      _fieldControllers.length > 2 &&
                      (widget.deck == null ||
                          i == _fieldControllers.length - 1);
                  return KeyedSubtree(
                    key: ObjectKey(_fieldControllers[i]),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            4,
                            _kDeckCreateFieldLabelTopPadding,
                            4,
                            _kDeckCreateFieldLabelBottomPadding,
                          ),
                          child: Text(
                            loc.addFactFieldFallback(i + 1),
                            style: DeckTextStyles.fieldLabel(theme),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: AppInput(
                                controller: _fieldControllers[i],
                                focusNode: _fieldFocusNodes[i],
                                hint: switch (i) {
                                  0 => loc.deckEditorFieldHint,
                                  1 => loc.deckEditorFieldHintSecond,
                                  _ => null,
                                },
                                style: DeckTextStyles.fieldInput(theme),
                                suffixConstraints:
                                    _kDeckCreateSuffixConstraints,
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: IgnorePointer(
                                    ignoring: !_fieldFocusNodes[i].hasFocus,
                                    child: AnimatedOpacity(
                                      duration: const Duration(
                                        milliseconds: 140,
                                      ),
                                      opacity: _fieldFocusNodes[i].hasFocus
                                          ? 1
                                          : 0,
                                      child: AppIconButton(
                                        icon: LucideIcons.trash2,
                                        tooltip:
                                            loc.deckEditorRemoveFieldTooltip,
                                        variant: canRemove
                                            ? AppIconButtonVariant.danger
                                            : AppIconButtonVariant.subtle,
                                        size: 17,
                                        iconSize: 17,
                                        constraints: kIconBtnConstraints,
                                        onPressed: !canRemove
                                            ? null
                                            : () {
                                                setState(() {
                                                  _fieldControllers
                                                      .removeAt(i)
                                                      .dispose();
                                                  _fieldFocusNodes
                                                      .removeAt(i)
                                                      .dispose();
                                                  _fieldTagControllers
                                                      .removeAt(i)
                                                      .dispose();
                                                });
                                              },
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FieldTagChip(
                              controller: _fieldTagControllers[i],
                              // The picker would sit where the save pops to.
                              enabled: !_saving,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                // Add field button.
                Align(
                  alignment: Alignment.center,
                  child: AppButton(
                    label: loc.deckCreateAddField,
                    variant: AppButtonVariant.ghost,
                    size: AppButtonSize.sm,
                    onPressed: _addField,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              DeckColumnsPreview(
                nameControllers: _fieldControllers,
                facts: _previewFacts,
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppInput(
            controller: createCubit.descriptionController,
            label: loc.createInputDeckDescription,
            hint: isImported
                ? loc.deckDescriptionProposeHint
                : loc.createInputDeckDescriptionHint,
            maxLines: 4,
            minLines: 2,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_submitError != null) {
                setState(() => _submitError = null);
              }
            },
          ),
          const SizedBox(height: 14),
          if (isImported) ...[
            AppInput(
              controller: _noteController,
              hint: loc.contributeOptionalMessageHint,
              maxLines: 3,
              minLines: 2,
              maxLength: 2000,
            ),
            const SizedBox(height: 14),
          ],

          AppButton(
            label: loc.save,
            variant: AppButtonVariant.primary,
            fullWidth: true,
            leading: DeckLoadingState(
              busy: _saving,
              child: const Icon(LucideIcons.save),
            ),
            onPressed: _saving
                ? null
                : () => _runSave(() async {
                    final deckListCubit = context.read<DeckListCubit>();
                    final navigator = Navigator.of(context);
                    // Read inputs now: the editor may close while requests run.
                    final fieldNames = _fieldControllers
                        .map((c) => c.text)
                        .toList();
                    final fieldTags = _fieldTagControllers
                        .map((c) => c.text)
                        .toList();
                    final descriptionText =
                        createCubit.descriptionController.text;
                    final note = _note;
                    final rate = createCubit.state.rate;
                    final form = _form();
                    setState(() => _submitError = null);
                    final result = await createCubit.submit(
                      fieldNames: fieldNames,
                      fieldTags: isImported || _tagsUnchanged(fieldTags)
                          ? null
                          : fieldTags,
                    );
                    if (!mounted) {
                      return;
                    }

                    if (!result.success) {
                      final msg = switch (result.error) {
                        DeckCreateError.nameEmpty => loc.deckEditorNameRequired,
                        DeckCreateError.descriptionEmpty =>
                          loc.deckEditorDescriptionRequired,
                        DeckCreateError.blankFieldName =>
                          loc.deckEditorFieldNamesRequired,
                        // Server failure: resolve() localizes known messages below and
                        // falls back to errorUnknown when the server sent none.
                        null => result.message ?? '',
                      };
                      setState(() => _submitError = msg);
                      return;
                    }

                    // Sync tags after successful save (diff-based).
                    final deckId = result.newDeckId ?? createCubit.state.deckId;
                    _committedFields = result.updatedFields ?? _committedFields;
                    _committedTags = result.updatedFieldTags ?? _committedTags;
                    _stored = true;
                    // Of an import only the rate is stored so far.
                    _initialForm = isImported
                        ? ([...?_initialForm]
                            ..[_kRateInForm] = form[_kRateInForm])
                        : form;
                    final updatedName = result.updatedDeckName;
                    if (updatedName != null) {
                      _storedDeck = (
                        updatedName,
                        // An import keeps the author's description until they accept.
                        isImported
                            ? widget.deck!.description
                            : result.updatedDescription!,
                        // Imports send no tags, so theirs stay as they were.
                        _committedTags ?? widget.deck!.fieldTags,
                        _committedFields ?? widget.deck!.fields,
                        rate,
                      );
                    }

                    if (deckId.isNotEmpty) {
                      Object? followUpError;
                      try {
                        await _syncTags(deckId, note: note);
                      } catch (e) {
                        followUpError = e;
                      }
                      // Suggestions don't depend on the tag sync succeeding.
                      if (isImported) {
                        try {
                          await _proposeDescription(
                            deckId,
                            descriptionText,
                            note: note,
                          );
                          await _proposeFieldRename(
                            deckId,
                            fieldNames,
                            fieldTags,
                            note: note,
                          );
                          _initialForm = form;
                        } catch (e) {
                          followUpError ??= e;
                        }
                      }
                      if (followUpError != null) {
                        if (!mounted) {
                          return;
                        }
                        final message = rawApiErrorMessage(followUpError);
                        setState(() => _submitError = message);
                        return;
                      }
                    }

                    await deckListCubit.onRefresh();
                    if (!mounted) {
                      return;
                    }
                    navigator.pop(_storedDeck);
                  }),
          ),
          if (_submitError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                ApiErrorMessages.resolve(_submitError, loc),
                style: DeckTextStyles.feedbackMessage(theme, scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
