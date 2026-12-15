/// Optional runtime endpoint override for approved local content assets.
///
/// When configured, published lesson image URLs retain their approved versioned
/// path while using the current machine/device-reachable origin.
class LocalAssetConfig {
  LocalAssetConfig._();

  static const String baseUrl = String.fromEnvironment(
    'CONTENT_ASSET_BASE_URL',
    defaultValue: '',
  );

  static String resolve(String storedUrl) {
    final source = Uri.tryParse(storedUrl);
    final base = Uri.tryParse(baseUrl);

    if (baseUrl.isEmpty ||
        source == null ||
        base == null ||
        !const {'http', 'https'}.contains(source.scheme) ||
        source.host.isEmpty ||
        !const {'http', 'https'}.contains(base.scheme) ||
        base.host.isEmpty) {
      return storedUrl;
    }

    return base
        .replace(
          path: source.path,
          query: source.hasQuery ? source.query : null,
          fragment: source.hasFragment ? source.fragment : null,
        )
        .toString();
  }
}
