enum MalaysiaCoverageType {
  nationwide,
  state,
  federalTerritory,
  city,
  district,
}

class MalaysiaCoverageOption {
  const MalaysiaCoverageOption({
    required this.id,
    required this.label,
    required this.query,
    required this.type,
    this.state,
  });

  final String id;
  final String label;
  final String query;
  final MalaysiaCoverageType type;
  final String? state;

  String get typeLabel => switch (type) {
    MalaysiaCoverageType.nationwide => 'Nationwide',
    MalaysiaCoverageType.state => 'State',
    MalaysiaCoverageType.federalTerritory => 'Federal territory',
    MalaysiaCoverageType.city => 'City / town',
    MalaysiaCoverageType.district => 'District',
  };

  String get searchText => '$label ${state ?? ''} $typeLabel'.toLowerCase();
}

const wholeMalaysiaCoverageId = 'nationwide:malaysia';
const maxCoverageSelections = 8;

const _states = <String>[
  'Johor',
  'Kedah',
  'Kelantan',
  'Melaka',
  'Negeri Sembilan',
  'Pahang',
  'Perak',
  'Perlis',
  'Pulau Pinang',
  'Sabah',
  'Sarawak',
  'Selangor',
  'Terengganu',
];

const _federalTerritories = <String>['Kuala Lumpur', 'Labuan', 'Putrajaya'];

// City/town names are based on the MCMC Postcode Dataset (June 2026):
// https://storage.data.gov.my/dictionaries/postcodes.csv
const _citiesByState = <String, String>{
  'Johor':
      'Ayer Hitam|Ayer Tawar 2|Bandar Penawar|Batu Pahat|Benut|Endau|Gelang Patah|Ibrahim International Business District|Iskandar Puteri|Johor Bahru|Kahang|Kluang|Kota Tinggi|Kulai|Layang-Layang|Masai|Mersing|Muar|Paloh|Pasir Gudang|Pekan Nenas|Pengerang|Pontian|Rengit|Segamat|Senai|Simpang Renggam|Skudai|Sri Gading|Tangkak|Ulu Tiram|Yong Peng',
  'Kedah':
      'Alor Setar|Ayer Hitam|Baling|Bandar Baru|Bedong|Bukit Kayu Hitam|Changloon|Gurun|Jeniang|Jitra|Karangan|Kepala Batas|Kodiang|Kota Kuala Muda|Kota Sarang Semut|Kuala Kedah|Kuala Ketil|Kuala Nerang|Kulim|Kupang|Langgar|Langkawi|Lubuk Merbau|Merbok|Padang Serai|Pendang|Pokok Sena|Relau|Serdang|Sik|Simpang Empat|Sungai Kechil Ilir|Sungai Petani|Tikam Batu|Yan',
  'Kelantan':
      'Ayer Lanas|Bachok|Gua Musang|Jeli|Kota Bharu|Kuala Krai|Machang|Melor|Pasir Mas|Pasir Puteh|Rantau Panjang|Tanah Merah|Tumpat|Wakaf Bharu',
  'Melaka':
      'Alor Gajah|Asahan|Ayer Keroh|Bemban|Durian Tunggal|Jasin|Kuala Sungai Baru|Lubok China|Masjid Tanah|Melaka|Merlimau|Selandar|Sungai Rambai|Sungai Udang|Tanjong Keling',
  'Negeri Sembilan':
      'Bahau|Bandar Enstek|Bandar Sri Jempol|Batu Kikir|Gemas|Gemencheh|Johol|Kota|Kuala Klawang|Kuala Pilah|Labu|Lenggeng|Linggi|Mantin|Nilai|Pasir Panjang|Port Dickson|Pusat Bandar Palong|Rantau|Rembau|Rompin|Seremban|Si Rusa|Simpang Durian|Simpang Pertang|Tampin|Tanjong Ipoh',
  'Pahang':
      'Bandar Pusat Jengka|Bandar Tun Razak|Benta|Bentong|Brinchang|Bukit Fraser|Cameron Highlands|Chenor|Gambang|Genting Highlands|Jerantut|Karak|Kemayan|Kuala Krau|Kuala Lipis|Kuala Rompin|Kuantan|Lanchang|Lurah Bilut|Maran|Mentakab|Muadzam Shah|Panching|Pekan|Raub|Sungai Lembing|Sungai Ruan|Temerloh|Triang',
  'Perak':
      'Ayer Tawar|Bagan Datuk|Bagan Serai|Bandar Seri Iskandar|Batu Gajah|Batu Kurau|Behrang|Bidor|Bota|Bruas|Changkat Jering|Changkat Keruing|Chemor|Chenderiang|Chenderong Balai|Chikus|Enggor|Gerik|Gopeng|Hutan Melintang|Ipoh|Jeram|Kampar|Kampong Gajah|Kamunting|Kuala Kangsar|Kuala Kurau|Kuala Sepetang|Lambor Kanan|Langkap|Lenggong|Lumut|Malim Nawar|Manong|Matang|Padang Rengas|Pantai Remis|Parit|Parit Buntar|Pengkalan Hulu|Pulau Pangkor|Pusing|Rantau Panjang|Sauk|Selama|Selekoh|Seri Manjong|Simpang|Simpang Ampat Semanggol|Siputeh|Sitiawan|Slim River|Sungai Siput|Sungai Sumun|Sungkai|Taiping|Taman Ipoh|Tanjong Malim|Tanjong Piandang|Tanjong Tualang|Tanjung Rambutan|Tapah|Tapah Road|Teluk Intan|Temoh|Trong|Tronoh|Ulu Bernam|Ulu Kinta',
  'Perlis':
      'Arau|Beseri|Kaki Bukit|Kangar|Kuala Perlis|Mata Ayer|Padang Besar|Simpang Ampat',
  'Pulau Pinang':
      'Air Itam|Balik Pulau|Batu Ferringhi|Bayan Lepas|Bukit Bendera|Bukit Mertajam|Butterworth|Gelugor|Jelutong|Kepala Batas|Kubang Semang|Minden|Nibong Tebal|Padang Tembak|Paya Terubong|Penaga|Perai|Permatang Pauh|Pulau Pinang|Seberang Jaya|Simpang Ampat|Sungai Jawi|Tanjung Bungah|Tasek Gelugor|Teluk Bahang',
  'Sabah':
      'Beaufort|Beluran|Bongawan|Kalabakan|Keningau|Kota Belud|Kota Kinabalu|Kinabatangan|Kota Marudu|Kuala Penyu|Kudat|Kunak|Lahad Datu|Likas|Membakut|Menumbok|Nabawan|Papar|Penampang|Ranau|Sandakan|Semporna|Sipitang|Tambunan|Tamparuli|Tawau|Tenom|Tuaran',
  'Sarawak':
      'Asajaya|Balingian|Baram|Bario|Bau|Bekenu|Belaga|Belawai|Betong|Bintangor|Bintulu|Dalat|Daro|Debak|Engkilili|Gedong|Julau|Kabong|Kanowit|Kapit|Kota Samarahan|Kuching|Lawas|Limbang|Lingga|Long Lama|Lubok Antu|Lundu|Matu|Miri|Mukah|Mulu|Nanga Medamit|Niah|Oya|Pakan|Pusa|Roban|Saratok|Sarikei|Sebauh|Sebuyau|Sematan|Serian|Sibu|Siburan|Simunjan|Song|Spaoh|Sri Aman|Tatau|Tebedu',
  'Selangor':
      'Ampang|Bandar Baru Bangi|Bandar Puncak Alam|Banting|Batang Kali|Batu Arang|Batu Caves|Beranang|Bestari Jaya|Bukit Rotan|Cheras|Cyberjaya|Dengkil|Hulu Langat|Jenjarom|Jeram|Kajang|Kapar|Klang|KLIA|Kuala Kubu Bharu|Kuala Selangor|Pelabuhan Klang|Petaling Jaya|Puchong|Pulau Carey|Rasa|Rawang|Sabak Bernam|Sekinchan|Semenyih|Sepang|Serdang|Serendah|Seri Kembangan|Shah Alam|Subang|Subang Jaya|Sungai Besar|Sungai Buloh|Sungai Pelek|Tanjong Karang|Tanjong Sepat|Telok Panglima Garang|Ulu Bernam',
  'Terengganu':
      'Ajil|Besut|Bukit Besi|Dungun|Jerteh|Kemaman|Kerteh|Ketengah Jaya|Kuala Berang|Kuala Besut|Kuala Terengganu|Marang|Paka|Permaisuri|Setiu',
  'W.P. Kuala Lumpur': 'Kuala Lumpur',
  'W.P. Labuan': 'Labuan',
  'W.P. Putrajaya': 'Putrajaya',
};

// Administrative districts are based on the DOSM Population by Administrative
// District dataset (2025 data):
// https://storage.dosm.gov.my/population/population_district.csv
const _districtsByState = <String, String>{
  'Johor':
      'Batu Pahat|Johor Bahru|Kluang|Kota Tinggi|Kulai|Mersing|Muar|Pontian|Segamat|Tangkak',
  'Kedah':
      'Baling|Bandar Baharu|Kota Setar|Kuala Muda|Kubang Pasu|Kulim|Langkawi|Padang Terap|Pendang|Pokok Sena|Sik|Yan',
  'Kelantan':
      'Bachok|Gua Musang|Jeli|Kecil Lojing|Kota Bharu|Kuala Krai|Machang|Pasir Mas|Pasir Puteh|Tanah Merah|Tumpat',
  'Melaka': 'Alor Gajah|Jasin|Melaka Tengah',
  'Negeri Sembilan':
      'Jelebu|Jempol|Kuala Pilah|Port Dickson|Rembau|Seremban|Tampin',
  'Pahang':
      'Bentong|Bera|Cameron Highlands|Jerantut|Kuantan|Lipis|Maran|Pekan|Raub|Rompin|Temerloh',
  'Perak':
      'Bagan Datuk|Batang Padang|Hilir Perak|Hulu Perak|Kampar|Kerian|Kinta|Kuala Kangsar|Larut dan Matang|Manjung|Muallim|Perak Tengah|Selama',
  'Pulau Pinang':
      'Barat Daya|Seberang Perai Selatan|Seberang Perai Tengah|Seberang Perai Utara|Timur Laut',
  'Sabah':
      'Beaufort|Beluran|Kalabakan|Keningau|Kinabatangan|Kota Belud|Kota Kinabalu|Kota Marudu|Kuala Penyu|Kudat|Kunak|Lahad Datu|Nabawan|Papar|Penampang|Pitas|Putatan|Ranau|Sandakan|Semporna|Sipitang|Tambunan|Tawau|Telupid|Tenom|Tongod|Tuaran',
  'Sarawak':
      'Asajaya|Bau|Belaga|Beluru|Betong|Bintulu|Bukit Mabong|Dalat|Daro|Julau|Kabong|Kanowit|Kapit|Kuching|Lawas|Limbang|Lubok Antu|Lundu|Maradong|Marudi|Matu|Miri|Mukah|Pakan|Pusa|Samarahan|Saratok|Sarikei|Sebauh|Selangau|Serian|Sibu|Simunjan|Song|Sri Aman|Subis|Tanjung Manis|Tatau|Tebedu|Telang Usan',
  'Selangor':
      'Gombak|Klang|Kuala Langat|Kuala Selangor|Petaling|Sabak Bernam|Sepang|Ulu Langat|Ulu Selangor',
  'Terengganu':
      'Besut|Dungun|Hulu Terengganu|Kemaman|Kuala Nerus|Kuala Terengganu|Marang|Setiu',
};

String _displayState(String sourceState) => switch (sourceState) {
  'W.P. Kuala Lumpur' => 'Kuala Lumpur',
  'W.P. Labuan' => 'Labuan',
  'W.P. Putrajaya' => 'Putrajaya',
  _ => sourceState,
};

String _slug(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

List<MalaysiaCoverageOption> _buildCoverageOptions() {
  final options = <MalaysiaCoverageOption>[
    const MalaysiaCoverageOption(
      id: wholeMalaysiaCoverageId,
      label: 'Whole Malaysia',
      query: '',
      type: MalaysiaCoverageType.nationwide,
    ),
    ..._states.map(
      (state) => MalaysiaCoverageOption(
        id: 'state:${_slug(state)}',
        label: state,
        query: state,
        type: MalaysiaCoverageType.state,
        state: state,
      ),
    ),
    ..._federalTerritories.map(
      (territory) => MalaysiaCoverageOption(
        id: 'territory:${_slug(territory)}',
        label: territory,
        query: territory,
        type: MalaysiaCoverageType.federalTerritory,
        state: territory,
      ),
    ),
  ];

  for (final entry in _citiesByState.entries) {
    final state = _displayState(entry.key);
    for (final city in entry.value.split('|')) {
      options.add(
        MalaysiaCoverageOption(
          id: 'city:${_slug(state)}:${_slug(city)}',
          label: city,
          query: '$city, $state',
          type: MalaysiaCoverageType.city,
          state: state,
        ),
      );
    }
  }

  for (final entry in _districtsByState.entries) {
    final state = _displayState(entry.key);
    for (final district in entry.value.split('|')) {
      options.add(
        MalaysiaCoverageOption(
          id: 'district:${_slug(state)}:${_slug(district)}',
          label: district,
          query: '$district, $state',
          type: MalaysiaCoverageType.district,
          state: state,
        ),
      );
    }
  }

  return List.unmodifiable(options);
}

final malaysiaCoverageOptions = _buildCoverageOptions();

final malaysiaCoverageById = <String, MalaysiaCoverageOption>{
  for (final option in malaysiaCoverageOptions) option.id: option,
};

bool isCoverageParent(MalaysiaCoverageOption option) =>
    option.type == MalaysiaCoverageType.state ||
    option.type == MalaysiaCoverageType.federalTerritory;

final coverageDescendantsByParentId = <String, List<MalaysiaCoverageOption>>{
  for (final parent in malaysiaCoverageOptions.where(isCoverageParent))
    parent.id: List.unmodifiable(
      malaysiaCoverageOptions.where(
        (option) =>
            (option.type == MalaysiaCoverageType.city ||
                option.type == MalaysiaCoverageType.district) &&
            option.state == parent.label,
      ),
    ),
};

final coverageParentIdByChildId = <String, String>{
  for (final entry in coverageDescendantsByParentId.entries)
    for (final child in entry.value) child.id: entry.key,
};

List<MalaysiaCoverageOption> coverageDescendants(String parentId) =>
    coverageDescendantsByParentId[parentId] ?? const [];

Set<String> normaliseCoverageSelection(
  Iterable<String> ids, {
  bool expandUnexpandedParents = false,
}) {
  final selected = ids.where(malaysiaCoverageById.containsKey).toSet();
  if (selected.contains(wholeMalaysiaCoverageId)) {
    return {wholeMalaysiaCoverageId};
  }

  for (final parentId in coverageDescendantsByParentId.keys) {
    if (!selected.contains(parentId)) continue;
    final descendants = coverageDescendants(parentId);
    final selectedDescendants = descendants.where(
      (option) => selected.contains(option.id),
    );
    if (expandUnexpandedParents && selectedDescendants.isEmpty) {
      selected.addAll(descendants.map((option) => option.id));
    }
  }

  for (final parentId in coverageDescendantsByParentId.keys) {
    if (!selected.contains(parentId)) continue;
    final hasSelectedDescendant = coverageDescendants(
      parentId,
    ).any((option) => selected.contains(option.id));
    if (!hasSelectedDescendant) selected.remove(parentId);
  }

  return selected.isEmpty ? {wholeMalaysiaCoverageId} : selected;
}

List<MalaysiaCoverageOption> selectedCoverageOptions(Iterable<String> ids) {
  final selectedIds = normaliseCoverageSelection(ids);
  if (selectedIds.contains(wholeMalaysiaCoverageId)) {
    return [malaysiaCoverageOptions.first];
  }
  final selectedParentIds = selectedIds
      .where(coverageDescendantsByParentId.containsKey)
      .toSet();
  return malaysiaCoverageOptions.where((option) {
    if (!selectedIds.contains(option.id)) return false;
    final parentId = coverageParentIdByChildId[option.id];
    return parentId == null || !selectedParentIds.contains(parentId);
  }).toList();
}

int coverageSelectionScopeCount(Iterable<String> ids) =>
    selectedCoverageOptions(ids).length;

int selectedDescendantCount(Iterable<String> ids, String parentId) {
  final selectedIds = ids.toSet();
  return coverageDescendants(
    parentId,
  ).where((option) => selectedIds.contains(option.id)).length;
}

List<String> selectedCoverageQueries(Iterable<String> ids) {
  final options = selectedCoverageOptions(ids);
  if (options.any((option) => option.type == MalaysiaCoverageType.nationwide)) {
    return const [''];
  }
  return options.map((option) => option.query).toSet().toList();
}

List<String> excludedCoverageQueries(Iterable<String> ids) {
  final selectedIds = normaliseCoverageSelection(ids);
  if (selectedIds.contains(wholeMalaysiaCoverageId)) return const [];
  final excluded = <String, String>{};

  for (final parentId in coverageDescendantsByParentId.keys) {
    if (!selectedIds.contains(parentId)) continue;
    final descendantsByQuery = <String, List<MalaysiaCoverageOption>>{};
    for (final child in coverageDescendants(parentId)) {
      descendantsByQuery
          .putIfAbsent(child.query.toLowerCase(), () => [])
          .add(child);
    }
    for (final entry in descendantsByQuery.entries) {
      final queryIsSelected = entry.value.any(
        (option) => selectedIds.contains(option.id),
      );
      if (!queryIsSelected) excluded[entry.key] = entry.value.first.query;
    }
  }

  return excluded.values.toList();
}
