/// Bangladesh districts and their common sub-areas / thanas.
/// Used for structured location selection in the listing form.
class BdLocations {
  static const List<String> districts = [
    'Dhaka', 'Gazipur', 'Narayanganj', 'Manikganj', 'Munshiganj',
    'Narsingdi', 'Tangail', 'Kishoreganj', 'Faridpur', 'Gopalganj',
    'Madaripur', 'Rajbari', 'Shariatpur',
    'Chittagong', "Cox's Bazar", 'Rangamati', 'Khagrachhari', 'Bandarban',
    'Comilla', 'Feni', 'Noakhali', 'Lakshmipur', 'Chandpur', 'Brahmanbaria',
    'Sylhet', 'Habiganj', 'Moulvibazar', 'Sunamganj',
    'Rajshahi', 'Bogura', 'Chapainawabganj', 'Joypurhat', 'Naogaon',
    'Natore', 'Pabna', 'Sirajganj',
    'Khulna', 'Bagerhat', 'Chuadanga', 'Jessore', 'Jhenaidah',
    'Kushtia', 'Magura', 'Meherpur', 'Narail', 'Satkhira',
    'Barisal', 'Bhola', 'Jhalokati', 'Patuakhali', 'Pirojpur',
    'Barguna',
    'Rangpur', 'Dinajpur', 'Gaibandha', 'Kurigram', 'Lalmonirhat',
    'Nilphamari', 'Panchagarh', 'Thakurgaon',
    'Mymensingh', 'Jamalpur', 'Netrokona', 'Sherpur',
  ];

  static const Map<String, List<String>> subAreas = {
    'Dhaka': [
      'Dhanmondi', 'Gulshan', 'Banani', 'Mirpur 1', 'Mirpur 2', 'Mirpur 10',
      'Mirpur 11', 'Mirpur 12', 'Mirpur 13', 'Mirpur 14',
      'Uttara Sector 1', 'Uttara Sector 3', 'Uttara Sector 4',
      'Uttara Sector 6', 'Uttara Sector 7', 'Uttara Sector 9',
      'Uttara Sector 10', 'Uttara Sector 11', 'Uttara Sector 13',
      'Badda', 'Rampura', 'Khilgaon', 'Bashabo', 'Malibagh',
      'Mohammadpur', 'Shyamoli', 'Lalmatia', 'Kalabagan',
      'Tejgaon', 'Farmgate', 'Karwan Bazar', 'Mohakhali',
      'Baridhara', 'Bashundhara', 'Aftabnagar',
      'Wari', 'Lalbagh', 'Hazaribagh', 'Campur', 'Eskaton',
      'Nakhalpara', 'Segunbagicha', 'Motijheel', 'Paltan', 'Arambagh',
      'Old Dhaka', 'Demra', 'Jatrabari', 'Kadamtali', 'Shanir Akhra',
      'Keraniganj', 'Shyampur', 'Rayerbazar', 'Jigatola',
      'Kafrul', 'Pallabi', 'Rupnagar', 'Senbag', 'Ibrahimpur',
      'East Rayer Bazar', 'Adabor', 'Mohammadpur Bus Stand', 'Pc Culture',
    ],
    'Gazipur': [
      'Tongi', 'Joydebpur', 'Konabari', 'Kashimpur', 'Gazipur Sadar',
      'Kapasia', 'Sreepur', 'Kaliakoir', 'Kaliganj',
    ],
    'Narayanganj': [
      'Narayanganj Sadar', 'Siddhirganj', 'Fatullah', 'Rupganj', 'Araihazar',
      'Bandar', 'Sonargaon',
    ],
    'Chittagong': [
      'Agrabad', 'Nasirabad', 'Halishahar', 'Patenga', 'GEC Circle',
      'Muradpur', 'Oxygen', 'Bahaddarhat', 'Chawkbazar',
      'Lalkhan Bazar', 'Kotowali', 'Double Mooring', 'Pahartali',
      'Bayazid', 'Chandgaon', 'Bakalia',
      'Khulshi', 'Firingi Bazar', 'Sadarghat', 'Enayet Bazar',
    ],
    "Cox's Bazar": [
      "Cox's Bazar Sadar", 'Ukhiya', 'Teknaf', 'Ramu', 'Chakaria',
    ],
    'Sylhet': [
      'Sylhet Sadar', 'Zindabazar', 'Amberkhana', 'Shibganj', 'Shahjalal Upashahar',
      'Kumarpara', 'Tilagarh', 'Akhalia', 'Mirabazar',
      'Beanibazar', 'Golapganj', 'Companiganj',
    ],
    'Rajshahi': [
      'Rajshahi Sadar', 'Boalia', 'Motihar', 'Shah Makhdum', 'Rajpara',
      'Paba', 'Godagari', 'Baghmara',
    ],
    'Khulna': [
      'Khulna Sadar', 'Sonadanga', 'Khalishpur', 'Khan Jahan Ali',
      'Daulatpur', 'Boyra', 'Rupsa',
    ],
    'Barisal': [
      'Barisal Sadar', 'Kotwali', 'Kashipur', 'Rupatali', 'Barishal City',
    ],
    'Comilla': [
      'Comilla Sadar', 'Kandirpar', 'Tomsom Bridge', 'Rajganj Bazar',
      'Burichang', 'Brahmanpara', 'Chandina',
    ],
    'Mymensingh': [
      'Mymensingh Sadar', 'Churkhai', 'Ganginarpar', 'BARD Area',
      'Valuka', 'Trishal', 'Phulbaria',
    ],
    'Bogura': [
      'Bogura Sadar', 'Satmatha', 'Thanahat', 'Sutrapur', 'Sherpur',
    ],
    'Jessore': [
      'Jessore Sadar', 'Benapole', 'Jhikargachha', 'Manirampur', 'Chougachha',
    ],
    'Rangpur': [
      'Rangpur Sadar', 'Guptapara', 'Mahiganj', 'Dhap', 'Haragach',
    ],
    'Dinajpur': [
      'Dinajpur Sadar', 'Birampur', 'Birganj', 'Fulbari', 'Parbatipur',
    ],
  };

  /// Returns sub-areas for a district, or a generic fallback list.
  static List<String> getSubAreas(String district) {
    final list = subAreas[district];
    if (list != null && list.isNotEmpty) return list;
    return ['Town area', 'North area', 'South area', 'East area', 'West area', 'Other'];
  }
}
