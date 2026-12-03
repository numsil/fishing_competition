// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'inquiry_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$inquiryRepositoryHash() => r'344808e4d1402f49dacd77cb42138fd83b74a9b7';

/// See also [inquiryRepository].
@ProviderFor(inquiryRepository)
final inquiryRepositoryProvider =
    AutoDisposeProvider<InquiryRepository>.internal(
      inquiryRepository,
      name: r'inquiryRepositoryProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$inquiryRepositoryHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef InquiryRepositoryRef = AutoDisposeProviderRef<InquiryRepository>;
String _$inquiryThreadsHash() => r'ced639c21fc3b6007aea7cc6e3c6a8274606027e';

/// See also [inquiryThreads].
@ProviderFor(inquiryThreads)
final inquiryThreadsProvider =
    AutoDisposeFutureProvider<List<InquiryThread>>.internal(
      inquiryThreads,
      name: r'inquiryThreadsProvider',
      debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
          ? null
          : _$inquiryThreadsHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef InquiryThreadsRef = AutoDisposeFutureProviderRef<List<InquiryThread>>;
String _$inquiryMessagesHash() => r'79da0c2f78275b9c1438c3cd565d623e8fd66540';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// See also [inquiryMessages].
@ProviderFor(inquiryMessages)
const inquiryMessagesProvider = InquiryMessagesFamily();

/// See also [inquiryMessages].
class InquiryMessagesFamily extends Family<AsyncValue<List<InquiryMessage>>> {
  /// See also [inquiryMessages].
  const InquiryMessagesFamily();

  /// See also [inquiryMessages].
  InquiryMessagesProvider call(String conversationId) {
    return InquiryMessagesProvider(conversationId);
  }

  @override
  InquiryMessagesProvider getProviderOverride(
    covariant InquiryMessagesProvider provider,
  ) {
    return call(provider.conversationId);
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'inquiryMessagesProvider';
}

/// See also [inquiryMessages].
class InquiryMessagesProvider
    extends AutoDisposeFutureProvider<List<InquiryMessage>> {
  /// See also [inquiryMessages].
  InquiryMessagesProvider(String conversationId)
    : this._internal(
        (ref) => inquiryMessages(ref as InquiryMessagesRef, conversationId),
        from: inquiryMessagesProvider,
        name: r'inquiryMessagesProvider',
        debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
            ? null
            : _$inquiryMessagesHash,
        dependencies: InquiryMessagesFamily._dependencies,
        allTransitiveDependencies:
            InquiryMessagesFamily._allTransitiveDependencies,
        conversationId: conversationId,
      );

  InquiryMessagesProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.conversationId,
  }) : super.internal();

  final String conversationId;

  @override
  Override overrideWith(
    FutureOr<List<InquiryMessage>> Function(InquiryMessagesRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: InquiryMessagesProvider._internal(
        (ref) => create(ref as InquiryMessagesRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        conversationId: conversationId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<InquiryMessage>> createElement() {
    return _InquiryMessagesProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is InquiryMessagesProvider &&
        other.conversationId == conversationId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, conversationId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin InquiryMessagesRef on AutoDisposeFutureProviderRef<List<InquiryMessage>> {
  /// The parameter `conversationId` of this provider.
  String get conversationId;
}

class _InquiryMessagesProviderElement
    extends AutoDisposeFutureProviderElement<List<InquiryMessage>>
    with InquiryMessagesRef {
  _InquiryMessagesProviderElement(super.provider);

  @override
  String get conversationId =>
      (origin as InquiryMessagesProvider).conversationId;
}

// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
