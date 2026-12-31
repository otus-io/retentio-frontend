import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:retentio/extensions/widget_extension.dart';

import '../../../models/card.dart';
import '../../../widgets/buttons_tab_bar.dart';
import '../card_widgets/card_audio.dart';
import '../card_widgets/card_image.dart';
import '../card_widgets/card_text.dart';
import '../card_widgets/card_video.dart';
import '../providers/audio_player.dart';

class FactContent extends ConsumerWidget {
  const FactContent({
    super.key,
    required this.items,
    required this.color,
    this.typographyDeckId,
    this.typographyIsFront = true,
    this.inline = false,
  });

  final List<Item> items;
  final Color color;
  final String? typographyDeckId;
  final bool typographyIsFront;

  /// When true, renders text/media in a vertical stack for multi-field cards
  /// instead of an expanded tab bar (avoids unbounded height in [ListView]).
  final bool inline;

  static IconData _tabIconForMedia(Item e) => switch (e.type) {
    'video' => LucideIcons.video,
    'image' => LucideIcons.image,
    String() => LucideIcons.fileText,
  };

  static Widget _mediaWidget(Item e) => switch (e.type) {
    'video' => CardVideo(url: e.value),
    'image' => Center(child: CardImage(url: e.value)),
    String() => const SizedBox.shrink(),
  };

  @override
  Widget build(BuildContext context, WidgetRef _) {
    final textLikeItems = <Item>[];
    final audioItems = <Item>[];
    final mediaTabs = <Item>[];

    for (final e in items) {
      switch (e.type) {
        case 'audio':
          audioItems.add(e);
        case 'json':
          break;
        case 'image':
        case 'video':
          mediaTabs.add(e);
        default:
          textLikeItems.add(e);
      }
    }

    final singleAudioScope = audioItems.length == 1;

    if (inline) {
      return _buildInlineContent(
        textLikeItems: textLikeItems,
        audioItems: audioItems,
        mediaTabs: mediaTabs,
        singleAudioScope: singleAudioScope,
      );
    }

    final showCombinedTab = textLikeItems.isNotEmpty || audioItems.isNotEmpty;

    final tabPages = <Widget>[];
    final tabWidgets = <Tab>[];

    if (showCombinedTab) {
      tabPages.add(
        _CombinedTextPane(
          textItems: textLikeItems,
          color: color,
          typographyDeckId: typographyDeckId,
          typographyIsFront: typographyIsFront,
        ),
      );
      tabWidgets.add(
        audioItems.isEmpty
            ? const Tab(icon: Icon(LucideIcons.fileText))
            : Tab(
                icon: const Icon(LucideIcons.fileText),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CombinedAudioTrailing(
                      audioItems: audioItems,
                      color: color,
                      singleAudioScope: singleAudioScope,
                    ),
                  ],
                ),
              ),
      );
    }

    for (final e in mediaTabs) {
      tabPages.add(_mediaWidget(e));
      tabWidgets.add(Tab(icon: Icon(_tabIconForMedia(e))));
    }

    if (tabPages.isEmpty) {
      tabPages.add(
        CardText(
          text: '',
          color: color,
          typographyDeckId: typographyDeckId,
          typographyIsFront: typographyIsFront,
        ),
      );
      tabWidgets.add(const Tab(icon: Icon(LucideIcons.fileText)));
    }

    // Single content type: skip TabBarView nesting to allow scrolling and
    // avoid the spurious top-border divider from the unused tab bar.
    // Audio normally lives on that tab bar — surface it under the pane instead.
    if (tabPages.length == 1) {
      Widget single = tabPages.first;
      if (audioItems.isNotEmpty) {
        single = Column(
          children: [
            Expanded(child: single),
            Align(
              alignment: Alignment.centerLeft,
              child: _CombinedAudioTrailing(
                audioItems: audioItems,
                color: color,
                singleAudioScope: singleAudioScope,
              ),
            ),
          ],
        );
      }
      if (singleAudioScope) {
        return ProviderScope(
          overrides: [
            audioUrlProvider.overrideWithValue(audioItems.first.value),
          ],
          child: single,
        );
      }
      return single;
    }

    Widget tree = DefaultTabController(
      key: const ValueKey('field_content_widget'),
      length: tabPages.length,
      child: Column(
        children: [
          TabBarView(children: tabPages).expanded(),
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(width: 0.3, color: color)),
            ),
            child: Row(
              children: [
                ButtonsTabBar(
                  backgroundColor: Colors.transparent,
                  unselectedBackgroundColor: Colors.transparent,
                  borderWidth: 1,
                  radius: 10,
                  borderColor: Colors.transparent,
                  unselectedBorderColor: Colors.transparent,
                  labelStyle: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                  ),
                  tabs: tabWidgets,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (singleAudioScope) {
      tree = ProviderScope(
        overrides: [audioUrlProvider.overrideWithValue(audioItems.first.value)],
        child: tree,
      );
    }

    return tree;
  }

  Widget _buildInlineContent({
    required List<Item> textLikeItems,
    required List<Item> audioItems,
    required List<Item> mediaTabs,
    required bool singleAudioScope,
  }) {
    final children = <Widget>[];

    if (textLikeItems.isNotEmpty) {
      children.add(
        _InlineTextPane(
          textItems: textLikeItems,
          color: color,
          typographyDeckId: typographyDeckId,
          typographyIsFront: typographyIsFront,
        ),
      );
    }

    if (audioItems.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _CombinedAudioTrailing(
            audioItems: audioItems,
            color: color,
            singleAudioScope: singleAudioScope,
            // Lines the icon up with the column name above it.
            alignment: Alignment.centerLeft,
          ),
        ),
      );
    }

    for (final e in mediaTabs) {
      children.add(
        Padding(padding: const EdgeInsets.only(top: 8), child: _mediaWidget(e)),
      );
    }

    if (children.isEmpty) {
      children.add(
        CardText(
          text: '',
          color: color,
          scrollable: false,
          typographyDeckId: typographyDeckId,
          typographyIsFront: typographyIsFront,
        ),
      );
    }

    Widget tree = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );

    if (singleAudioScope) {
      tree = ProviderScope(
        overrides: [audioUrlProvider.overrideWithValue(audioItems.first.value)],
        child: tree,
      );
    }

    return tree;
  }
}

class _CombinedAudioTrailing extends StatelessWidget {
  const _CombinedAudioTrailing({
    required this.audioItems,
    required this.color,
    required this.singleAudioScope,
    this.alignment = Alignment.center,
  });

  final List<Item> audioItems;
  final Color color;
  final bool singleAudioScope;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in audioItems)
          CardAudio(
            audioUrl: a.value,
            autoplayItem: a,
            color: color,
            compact: true,
            alignment: alignment,
            useExternalScope: singleAudioScope,
          ),
      ],
    );
  }
}

class _InlineTextPane extends StatelessWidget {
  const _InlineTextPane({
    required this.textItems,
    required this.color,
    this.typographyDeckId,
    this.typographyIsFront = true,
  });

  final List<Item> textItems;
  final Color color;
  final String? typographyDeckId;
  final bool typographyIsFront;

  @override
  Widget build(BuildContext context) {
    final nonEmpty = textItems.where((t) => t.value.trim().isNotEmpty).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < nonEmpty.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i < nonEmpty.length - 1 ? 8 : 0),
            child: CardText(
              text: nonEmpty[i].value,
              color: color,
              scrollable: false,
              typographyDeckId: typographyDeckId,
              typographyIsFront: typographyIsFront,
              textAlign: TextAlign.start,
            ),
          ),
      ],
    );
  }
}

/// Text for the combined field tab; audio controls live on the tab bar by the note icon.
class _CombinedTextPane extends StatefulWidget {
  const _CombinedTextPane({
    required this.textItems,
    required this.color,
    this.typographyDeckId,
    this.typographyIsFront = true,
  });

  final List<Item> textItems;
  final Color color;
  final String? typographyDeckId;
  final bool typographyIsFront;

  @override
  State<_CombinedTextPane> createState() => _CombinedTextPaneState();
}

class _CombinedTextPaneState extends State<_CombinedTextPane> {
  late final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Scrollbar(
          controller: _scrollController,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final t in widget.textItems)
                      if (t.value.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: CardText(
                            text: t.value,
                            color: widget.color,
                            scrollable: false,
                            typographyDeckId: widget.typographyDeckId,
                            typographyIsFront: widget.typographyIsFront,
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
