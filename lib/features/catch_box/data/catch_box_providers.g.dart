// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catch_box_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$catchBoxStoreHash() => r'd95a03ec3fad872f18416f8200b81207a68d1511';

/// See also [catchBoxStore].
@ProviderFor(catchBoxStore)
final catchBoxStoreProvider = Provider<CatchBoxStore>.internal(
  catchBoxStore,
  name: r'catchBoxStoreProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$catchBoxStoreHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CatchBoxStoreRef = ProviderRef<CatchBoxStore>;
String _$catchSubmitRepositoryHash() =>
    r'b8550f9c89f1e5936f7e194521cecec1c9d6633d';

/// 테스트에서 가짜로 바꿔 끼울 수 있게 인터페이스로 낸다.
///
/// Copied from [catchSubmitRepository].
@ProviderFor(catchSubmitRepository)
final catchSubmitRepositoryProvider = Provider<CatchSubmitApi>.internal(
  catchSubmitRepository,
  name: r'catchSubmitRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$catchSubmitRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CatchSubmitRepositoryRef = ProviderRef<CatchSubmitApi>;
String _$catchBoxUploaderHash() => r'e41beb3343c0fad246d837b4a3688aadb8b3d4f8';

/// See also [catchBoxUploader].
@ProviderFor(catchBoxUploader)
final catchBoxUploaderProvider = Provider<CatchBoxUploader>.internal(
  catchBoxUploader,
  name: r'catchBoxUploaderProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$catchBoxUploaderHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CatchBoxUploaderRef = ProviderRef<CatchBoxUploader>;
String _$leagueEndReminderSchedulerHash() =>
    r'557487e0d7b55ce36462de6ab669693700c62e5d';

/// 리그 종료 알림 예약기. 앱에 하나만 둔다 — 화면이 다시 만들어져도
/// 예약·취소가 한 줄로 이어진다. 테스트에서 가짜로 바꿔 끼운다.
///
/// Copied from [leagueEndReminderScheduler].
@ProviderFor(leagueEndReminderScheduler)
final leagueEndReminderSchedulerProvider =
    Provider<LeagueEndReminderScheduler>.internal(
      leagueEndReminderScheduler,
      name: r'leagueEndReminderSchedulerProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$leagueEndReminderSchedulerHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef LeagueEndReminderSchedulerRef = ProviderRef<LeagueEndReminderScheduler>;
String _$catchBoxItemsHash() => r'c31454f37c4df1279a501425feb80e9bef34fbc5';

/// 지금 계정의 보관함 목록. 처음 한 번, 그리고 보관함이 바뀔 때마다.
///
/// ref.watch 는 빌드 안에서 바로 부른다 (async* 본문 안에서 부르면 다시
/// 빌드될 때 로그인 상태 구독이 잠깐 끊겨 목록이 비었다 찼다 한다).
///
/// Copied from [catchBoxItems].
@ProviderFor(catchBoxItems)
final catchBoxItemsProvider =
    AutoDisposeStreamProvider<List<CatchBoxItem>>.internal(
      catchBoxItems,
      name: r'catchBoxItemsProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$catchBoxItemsHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef CatchBoxItemsRef = AutoDisposeStreamProviderRef<List<CatchBoxItem>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
