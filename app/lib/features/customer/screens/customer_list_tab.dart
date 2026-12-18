import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/async_body.dart';
import '../../../core/error/error_messages.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_typography.dart';
import '../../../design/widgets/app_end_line.dart';
import '../../../design/widgets/app_choice_chip.dart';
import '../../../design/widgets/app_error_retry.dart';
import '../../../design/widgets/app_fab.dart';
import '../../../design/widgets/app_icon_toggle.dart';
import '../../../design/widgets/app_search_field.dart';
import '../../../design/widgets/app_segment.dart';
import '../../../l10n/app_strings.dart';
import '../../auth/state/shop_selection.dart';
import '../state/customer_list_controller.dart';
import '../state/customer_view_mode.dart';
import '../../../core/time/search_debouncer.dart';
import '../state/consent_providers.dart';
import '../state/intake_providers.dart';
import 'received_intake_screens.dart';
import 'sent_forms_screen.dart';
import 'family_card_view.dart';

/// 홈의 "고객" 탭 — 제목과 반려동물 수, 보기 전환, 정렬, 쉬는 아이 포함,
/// 검색창, 가족 카드 목록(아래로 내리면 다음 페이지).
class CustomerListTab extends ConsumerStatefulWidget {
  const CustomerListTab({super.key});

  @override
  ConsumerState<CustomerListTab> createState() => _CustomerListTabState();
}

class _CustomerListTabState extends ConsumerState<CustomerListTab> {
  static const _sorts = ['recent', 'name', 'last_visit'];

  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final SearchDebouncer _debouncer = SearchDebouncer(
    onSearch: (q) => setState(() {
      _q = q;
      _scrollToTop();
    }),
  );

  String _q = '';
  String _sort = 'recent';
  bool _includePassed = false;

  /// 조건이 바뀌어 새로 불러오는 동안 앞선 결과를 그대로 보인다(깜빡임 방지).
  CustomerListState? _lastShown;

  /// 검색어·정렬·쉬는 아이 포함이 바뀌면 목록 스크롤을 맨 위로 되돌린다.
  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    _search.addListener(() => _debouncer.onChanged(_search.value));
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _debouncer.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  CustomerListQuery? get _query {
    final shopId = ref.read(selectedShopIdProvider);
    if (shopId == null) return null;
    return (
      shopId: shopId,
      q: _q,
      sort: _sort,
      includePassed: _includePassed,
      hideResting: !_includePassed,
    );
  }

  /// 빈 화면이 "쉬는 아이만 있어요"인지 가르려고 읽는 쿼리 — [쉬는 아이 포함]을
  /// 누르면 만들어질 쿼리와 같은 키다. 검색 중이거나 이미 포함이면 읽지 않는다.
  CustomerListQuery? get _restingProbe {
    final query = _query;
    if (query == null || _q.isNotEmpty || _includePassed) return null;
    return (
      shopId: query.shopId,
      q: '',
      sort: _sort,
      includePassed: true,
      hideResting: false,
    );
  }

  /// 끝에서 400px 안으로 내려오면 다음 페이지를 부른다. 다음 페이지가 한 번
  /// 실패했으면 스크롤로는 다시 부르지 않는다 — 목록 끝의 "다시 시도"로만.
  void _maybeLoadMore() {
    final query = _query;
    if (query == null || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter > 400) return;
    final provider = customerListControllerProvider(query);
    if (ref.read(provider).value?.loadMoreError != null) return;
    ref.read(provider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(selectedShopIdProvider); // 매장이 바뀌면 다시 그린다
    final query = _query;
    final mode =
        ref.watch(customerViewModeProvider).value ?? CustomerViewMode.list;
    final async = query == null
        ? const AsyncValue<CustomerListState>.loading()
        : ref.watch(customerListControllerProvider(query));
    final shown = async.value ?? (async.isLoading ? _lastShown : null);
    if (async.value != null) _lastShown = async.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(AppStrings.customersTitle, style: AppTypography.titleKo),
              const SizedBox(width: AppSpacing.sm),
              if (shown != null)
                Text(
                  AppStrings.petCountText(shown.petCount),
                  style: AppTypography.caption,
                ),
              const Spacer(),
              AppIconToggle(
                icons: const [Icons.view_list, Icons.grid_view],
                labels: const [AppStrings.viewAsList, AppStrings.viewAsGrid],
                currentIndex: mode.index,
                onChanged: (i) => ref
                    .read(customerViewModeProvider.notifier)
                    .select(CustomerViewMode.values[i]),
              ),
            ],
          ),
        ),
        // 보낸 서류(⑪) — 살아 있는 링크가 있을 때만 보인다.
        const SentFormsEntry(),
        // 받은 문진표(⑪-C) — 아직 등록하지 않은 답이 있을 때만 보인다.
        const ReceivedIntakeEntry(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          // 둘이 한 줄에 들어가지 않으면(좁은 폰, 큰 글자) 쉬는 아이 포함이 아랫줄로 간다.
          child: AppEndLine(
            centered: true,
            start: AppSegment(
              labels: const [
                AppStrings.sortRecent,
                AppStrings.sortName,
                AppStrings.sortLastVisit,
              ],
              currentIndex: _sorts.indexOf(_sort),
              onChanged: (i) => setState(() {
                _sort = _sorts[i];
                _scrollToTop();
              }),
            ),
            end: AppChoiceChip(
              label: AppStrings.includeResting,
              selected: _includePassed,
              onTap: () => setState(() {
                _includePassed = !_includePassed;
                _scrollToTop();
              }),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: AppSearchField(
            controller: _search,
            hintText: AppStrings.customerSearchHint,
          ),
        ),
        Expanded(
          child: AsyncBody<CustomerListState>(
            // 조건이 바뀌어 새로 불러오는 동안은 앞선 결과를 그대로 보인다.
            value: shown != null && !async.hasValue
                ? AsyncData(shown)
                : async,
            onRetry: () =>
                ref.invalidate(customerListControllerProvider(query!)),
            onRefresh: () {
              // 보호자가 그 사이 낸 문진표·닫힌 링크도 함께 다시 읽는다.
              ref.invalidate(receivedIntakeProvider(query!.shopId));
              ref.invalidate(sentFormsProvider(query.shopId));
              final probe = _restingProbe;
              if (probe != null) {
                ref.invalidate(customerListControllerProvider(probe));
              }
              return ref.refresh(customerListControllerProvider(query).future);
            },
            builder: (state) => _CardList(
              state: state,
              mode: mode,
              searching: _q.isNotEmpty,
              restingProbe: _restingProbe,
              scroll: _scroll,
              onRetryMore: () => ref
                  .read(customerListControllerProvider(query!).notifier)
                  .loadMore(),
            ),
          ),
        ),
      ],
    );
  }
}

class _CardList extends StatelessWidget {
  const _CardList({
    required this.state,
    required this.mode,
    required this.searching,
    required this.restingProbe,
    required this.scroll,
    required this.onRetryMore,
  });

  final CustomerListState state;
  final CustomerViewMode mode;
  final bool searching;

  /// 빈 화면에서 아이가 전부 쉬는 아이인지 보려고 읽을 쿼리. 읽지 않을 때는 null.
  final CustomerListQuery? restingProbe;
  final ScrollController scroll;
  final VoidCallback onRetryMore;

  @override
  Widget build(BuildContext context) {
    if (state.items.isEmpty) {
      // 비어 있어도 당겨서 새로고침이 되게 스크롤 면에 둔다.
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: _EmptyCustomers(
                  searching: searching,
                  restingProbe: restingProbe,
                ),
              ),
            ),
          ),
        ],
      );
    }
    // 아래 여백은 떠 있는 탭바와 + 버튼 몫이다 — 끝까지 굴리면 마지막 카드가 + 버튼 위로 올라온다.
    return ListView.builder(
      controller: scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppFab.listEndSpace(context),
      ),
      itemCount: state.items.length + 1,
      itemBuilder: (context, index) {
        if (index == state.items.length) {
          if (state.loadingMore) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (state.loadMoreError != null) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: AppErrorRetry.row(
                message: loadMessageFor(state.loadMoreError!),
                onRetry: onRetryMore,
              ),
            );
          }
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: FamilyCardView(card: state.items[index], mode: mode),
        );
      },
    );
  }
}

/// 고객 목록이 빈 화면의 글. 포함을 켠 쿼리에 아이가 있으면 "쉬는 아이만 있어요"로
/// 바꾼다(읽는 중·실패·정말 빈 경우는 그대로).
class _EmptyCustomers extends ConsumerWidget {
  const _EmptyCustomers({required this.searching, required this.restingProbe});

  final bool searching;
  final CustomerListQuery? restingProbe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final probe = restingProbe;
    final onlyResting =
        probe != null &&
        (ref.watch(customerListControllerProvider(probe)).value?.items ??
                const [])
            .isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          searching
              ? AppStrings.customersNoMatch
              : onlyResting
              ? AppStrings.customersOnlyResting
              : AppStrings.customersEmpty,
          style: AppTypography.body,
        ),
        if (!searching) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            onlyResting
                ? AppStrings.customersOnlyRestingCaption
                : AppStrings.customersEmptyCaption,
            style: AppTypography.caption,
          ),
        ],
      ],
    );
  }
}
