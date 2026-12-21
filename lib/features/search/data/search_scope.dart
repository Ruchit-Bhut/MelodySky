/// What a search looks through; also the chips under the search field.
enum SearchScope {
  all('All'),
  songs('Songs'),
  folders('Folders'),
  artists('Artists'),
  albums('Albums'),
  playlists('Playlists');

  const SearchScope(this.label);

  final String label;

  bool includes(SearchScope section) => this == all || this == section;
}
