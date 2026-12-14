import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

class NearbyLocation {
  final String name;
  final String district;
  final double lat;
  final double lng;
  final List<String> aliases;
  final double? distanceKm;

  const NearbyLocation({
    required this.name,
    required this.district,
    required this.lat,
    required this.lng,
    this.aliases = const [],
    this.distanceKm,
  });

  NearbyLocation withDistance(double km) {
    return NearbyLocation(
      name: name,
      district: district,
      lat: lat,
      lng: lng,
      aliases: aliases,
      distanceKm: km,
    );
  }
}

class LocationNearbyService {
  // ───────────────────────────────────────────────────────────────────────────
  // Comprehensive Offline Geo-Database for:
  // Bengaluru (Central, South, South-East, East/IT Corridor, North/Airport, West)
  // & Surrounding Areas (100% Free, 0ms latency, zero internet needed)
  // ───────────────────────────────────────────────────────────────────────────
  static const List<NearbyLocation> _db = [
    // ── CENTRAL & CORE ──────────────────────────────────────────────────────
    NearbyLocation(
      name: 'Majestic',
      district: 'Bengaluru Central',
      lat: 12.9767,
      lng: 77.5713,
      aliases: ['KBS', 'Kempegowda Bus Station', 'Bangalore City', 'SBC', 'Majestic Bus Stand'],
    ),
    NearbyLocation(
      name: 'MG Road',
      district: 'Bengaluru Central',
      lat: 12.9756,
      lng: 77.6066,
      aliases: ['M G Road', 'Mahatma Gandhi Road', 'Trinity'],
    ),
    NearbyLocation(
      name: 'Brigade Road',
      district: 'Bengaluru Central',
      lat: 12.9718,
      lng: 77.6074,
      aliases: ['Brigade'],
    ),
    NearbyLocation(
      name: 'Shivajinagar',
      district: 'Bengaluru Central',
      lat: 12.9857,
      lng: 77.6057,
      aliases: ['Shivaji Nagar'],
    ),
    NearbyLocation(
      name: 'Commercial Street',
      district: 'Bengaluru Central',
      lat: 12.9822,
      lng: 77.6083,
    ),
    NearbyLocation(
      name: 'Cubbon Park',
      district: 'Bengaluru Central',
      lat: 12.9764,
      lng: 77.5929,
      aliases: ['Vidhana Soudha', 'KR Circle'],
    ),
    NearbyLocation(
      name: 'Indiranagar',
      district: 'Bengaluru Central',
      lat: 12.9784,
      lng: 77.6408,
      aliases: ['Indira Nagar', '100 Feet Road', 'CMH Road'],
    ),
    NearbyLocation(
      name: 'Ulsoor',
      district: 'Bengaluru Central',
      lat: 12.9817,
      lng: 77.6285,
      aliases: ['Halasuru'],
    ),
    NearbyLocation(
      name: 'Domlur',
      district: 'Bengaluru Central',
      lat: 12.9610,
      lng: 77.6387,
      aliases: ['EGL', 'Embassy Golf Links'],
    ),
    NearbyLocation(
      name: 'Frazer Town',
      district: 'Bengaluru Central',
      lat: 12.9971,
      lng: 77.6143,
      aliases: ['Pulikeshi Nagar'],
    ),
    NearbyLocation(
      name: 'Cox Town',
      district: 'Bengaluru Central',
      lat: 12.9958,
      lng: 77.6256,
    ),
    NearbyLocation(
      name: 'Benson Town',
      district: 'Bengaluru Central',
      lat: 13.0005,
      lng: 77.6020,
    ),
    NearbyLocation(
      name: 'Vasanth Nagar',
      district: 'Bengaluru Central',
      lat: 12.9912,
      lng: 77.5898,
      aliases: ['Vasanthnagar', 'Cunningham Road'],
    ),
    NearbyLocation(
      name: 'Richmond Town',
      district: 'Bengaluru Central',
      lat: 12.9660,
      lng: 77.6015,
      aliases: ['Richmond Circle', 'Langford Town'],
    ),
    NearbyLocation(
      name: 'Shantinagar',
      district: 'Bengaluru Central',
      lat: 12.9598,
      lng: 77.5966,
      aliases: ['Shanthi Nagar', 'Shanti Nagar'],
    ),
    NearbyLocation(
      name: 'Austin Town',
      district: 'Bengaluru Central',
      lat: 12.9612,
      lng: 77.6152,
    ),
    NearbyLocation(
      name: 'Koramangala',
      district: 'Bengaluru Central',
      lat: 12.9352,
      lng: 77.6245,
      aliases: [
        'Kormangala',
        'Koramangala 1st Block',
        'Koramangala 2nd Block',
        'Koramangala 3rd Block',
        'Koramangala 4th Block',
        'Koramangala 5th Block',
        'Koramangala 6th Block',
        'Koramangala 7th Block',
        'Koramangala 8th Block',
        'Sony World',
        'Forum Mall',
      ],
    ),
    NearbyLocation(
      name: 'Adugodi',
      district: 'Bengaluru Central',
      lat: 12.9437,
      lng: 77.6089,
    ),
    NearbyLocation(
      name: 'Ejipura',
      district: 'Bengaluru Central',
      lat: 12.9433,
      lng: 77.6317,
    ),
    NearbyLocation(
      name: 'Wilson Garden',
      district: 'Bengaluru Central',
      lat: 12.9482,
      lng: 77.5968,
    ),

    // ── SOUTH & SOUTH-EAST ──────────────────────────────────────────────────
    NearbyLocation(
      name: 'Jayanagar',
      district: 'Bengaluru South',
      lat: 12.9299,
      lng: 77.5824,
      aliases: ['Jaya Nagar', 'Jayanagar 4th Block', 'Jayanagar 9th Block'],
    ),
    NearbyLocation(
      name: 'JP Nagar',
      district: 'Bengaluru South',
      lat: 12.9063,
      lng: 77.5857,
      aliases: ['J P Nagar', 'Jayaprakash Narayan Nagar', 'JP Nagar 7th Phase'],
    ),
    NearbyLocation(
      name: 'BTM Layout',
      district: 'Bengaluru South',
      lat: 12.9166,
      lng: 77.6101,
      aliases: ['BTM', 'BTM 1st Stage', 'BTM 2nd Stage', 'Udupi Garden'],
    ),
    NearbyLocation(
      name: 'Bannerghatta Road',
      district: 'Bengaluru South',
      lat: 12.8895,
      lng: 77.5970,
      aliases: ['Bannerghatta', 'BG Road', 'IIM Bangalore', 'Meenakshi Mall'],
    ),
    NearbyLocation(
      name: 'Banashankari',
      district: 'Bengaluru South',
      lat: 12.9255,
      lng: 77.5468,
      aliases: ['BSK', 'Banashankari 2nd Stage', 'Banashankari 3rd Stage'],
    ),
    NearbyLocation(
      name: 'Basavanagudi',
      district: 'Bengaluru South',
      lat: 12.9406,
      lng: 77.5738,
      aliases: ['Gandhi Bazaar', 'NR Colony'],
    ),
    NearbyLocation(
      name: 'Kumaraswamy Layout',
      district: 'Bengaluru South',
      lat: 12.9042,
      lng: 77.5625,
      aliases: ['KS Layout'],
    ),
    NearbyLocation(
      name: 'Padmanabhanagar',
      district: 'Bengaluru South',
      lat: 12.9167,
      lng: 77.5567,
      aliases: ['Padmanabha Nagar'],
    ),
    NearbyLocation(
      name: 'Uttarahalli',
      district: 'Bengaluru South',
      lat: 12.9070,
      lng: 77.5430,
    ),
    NearbyLocation(
      name: 'Girinagar',
      district: 'Bengaluru South',
      lat: 12.9396,
      lng: 77.5450,
    ),
    NearbyLocation(
      name: 'HSR Layout',
      district: 'Bengaluru South-East',
      lat: 12.9116,
      lng: 77.6389,
      aliases: ['HSR', 'H S R Layout', 'Agara', 'HSR Sector 1', 'HSR Sector 2'],
    ),
    NearbyLocation(
      name: 'Bellandur',
      district: 'Bengaluru South-East',
      lat: 12.9260,
      lng: 77.6762,
      aliases: ['Ecospace', 'Eco Space', 'Iblur'],
    ),
    NearbyLocation(
      name: 'Sarjapur Road',
      district: 'Bengaluru South-East',
      lat: 12.9102,
      lng: 77.6848,
      aliases: ['Sarjapur', 'Sarjapura', 'Kaikondrahalli', 'Carmelaram', 'Wipro Gate'],
    ),
    NearbyLocation(
      name: 'Haralur',
      district: 'Bengaluru South-East',
      lat: 12.9006,
      lng: 77.6512,
      aliases: ['Harlur'],
    ),
    NearbyLocation(
      name: 'Kudlu Gate',
      district: 'Bengaluru South-East',
      lat: 12.8902,
      lng: 77.6410,
      aliases: ['Kudlu'],
    ),
    NearbyLocation(
      name: 'Bommanahalli',
      district: 'Bengaluru South-East',
      lat: 12.9012,
      lng: 77.6248,
      aliases: ['Roopena Agrahara'],
    ),
    NearbyLocation(
      name: 'Hongasandra',
      district: 'Bengaluru South-East',
      lat: 12.8975,
      lng: 77.6285,
    ),
    NearbyLocation(
      name: 'Begur',
      district: 'Bengaluru South-East',
      lat: 12.8787,
      lng: 77.6272,
      aliases: ['Begur Road'],
    ),
    NearbyLocation(
      name: 'Electronic City',
      district: 'Bengaluru South-East',
      lat: 12.8452,
      lng: 77.6602,
      aliases: [
        'E-City',
        'ECity',
        'E City',
        'Electronic City Phase 1',
        'Neeladri Nagar',
        'Konappana Agrahara',
      ],
    ),
    NearbyLocation(
      name: 'Electronic City Phase 2',
      district: 'Bengaluru South-East',
      lat: 12.8406,
      lng: 77.6764,
      aliases: ['E-City Phase 2', 'ECity Phase 2', 'Veerasandra'],
    ),
    NearbyLocation(
      name: 'Bommasandra',
      district: 'Bengaluru South-East',
      lat: 12.8165,
      lng: 77.6940,
      aliases: ['Bommasandra Industrial Area'],
    ),
    NearbyLocation(
      name: 'Chandapura',
      district: 'Bengaluru South-East',
      lat: 12.8012,
      lng: 77.7037,
    ),
    NearbyLocation(
      name: 'Attibele',
      district: 'Bengaluru South-East',
      lat: 12.7782,
      lng: 77.7706,
    ),
    NearbyLocation(
      name: 'Jigani',
      district: 'Bengaluru South',
      lat: 12.7824,
      lng: 77.6437,
    ),
    NearbyLocation(
      name: 'Hulimavu',
      district: 'Bengaluru South',
      lat: 12.8778,
      lng: 77.6020,
    ),
    NearbyLocation(
      name: 'Gottigere',
      district: 'Bengaluru South',
      lat: 12.8565,
      lng: 77.5882,
    ),
    NearbyLocation(
      name: 'Arekere',
      district: 'Bengaluru South',
      lat: 12.8856,
      lng: 77.5963,
    ),
    NearbyLocation(
      name: 'Konanakunte',
      district: 'Bengaluru South',
      lat: 12.8794,
      lng: 77.5681,
      aliases: ['Konanakunte Cross'],
    ),
    NearbyLocation(
      name: 'Kanakapura Road',
      district: 'Bengaluru South',
      lat: 12.8750,
      lng: 77.5470,
      aliases: ['Talaghattapura', 'Vajarahalli'],
    ),
    NearbyLocation(
      name: 'Anjanapura',
      district: 'Bengaluru South',
      lat: 12.8558,
      lng: 77.5612,
    ),
    NearbyLocation(
      name: 'Silk Board',
      district: 'Bengaluru South-East',
      lat: 12.9177,
      lng: 77.6238,
      aliases: ['Central Silk Board', 'CSB', 'Silkboard'],
    ),
    NearbyLocation(
      name: 'Madiwala',
      district: 'Bengaluru South-East',
      lat: 12.9226,
      lng: 77.6174,
      aliases: ['Madiwala Market'],
    ),

    // ── EAST & IT CORRIDOR ──────────────────────────────────────────────────
    NearbyLocation(
      name: 'Whitefield',
      district: 'Bengaluru East',
      lat: 12.9698,
      lng: 77.7500,
      aliases: ['White Field', 'Phoenix Marketcity'],
    ),
    NearbyLocation(
      name: 'ITPL',
      district: 'Bengaluru East',
      lat: 12.9855,
      lng: 77.7366,
      aliases: ['ITPB', 'International Tech Park', 'Pattandur Agrahara'],
    ),
    NearbyLocation(
      name: 'Marathahalli',
      district: 'Bengaluru East',
      lat: 12.9592,
      lng: 77.6974,
      aliases: ['Marathalli', 'Marathahalli Bridge'],
    ),
    NearbyLocation(
      name: 'Brookefield',
      district: 'Bengaluru East',
      lat: 12.9657,
      lng: 77.7186,
      aliases: ['Brookfield', 'AECS Layout'],
    ),
    NearbyLocation(
      name: 'Kundalahalli',
      district: 'Bengaluru East',
      lat: 12.9675,
      lng: 77.7155,
      aliases: ['Kundalahalli Gate'],
    ),
    NearbyLocation(
      name: 'Kadugodi',
      district: 'Bengaluru East',
      lat: 12.9987,
      lng: 77.7606,
      aliases: ['Kadugodi Tree Park'],
    ),
    NearbyLocation(
      name: 'Hope Farm',
      district: 'Bengaluru East',
      lat: 12.9838,
      lng: 77.7530,
      aliases: ['Hopefarm', 'Hope Farm Junction'],
    ),
    NearbyLocation(
      name: 'Varthur',
      district: 'Bengaluru East',
      lat: 12.9406,
      lng: 77.7469,
      aliases: ['Varthur Kodi'],
    ),
    NearbyLocation(
      name: 'Panathur',
      district: 'Bengaluru East',
      lat: 12.9367,
      lng: 77.7043,
    ),
    NearbyLocation(
      name: 'Mahadevapura',
      district: 'Bengaluru East',
      lat: 12.9875,
      lng: 77.6920,
      aliases: ['Bagmane Constellation'],
    ),
    NearbyLocation(
      name: 'Hoodi',
      district: 'Bengaluru East',
      lat: 12.9918,
      lng: 77.7160,
      aliases: ['Hoodi Circle'],
    ),
    NearbyLocation(
      name: 'KR Puram',
      district: 'Bengaluru East',
      lat: 13.0012,
      lng: 77.6961,
      aliases: ['K R Puram', 'Krishnarajapuram'],
    ),
    NearbyLocation(
      name: 'Ramamurthy Nagar',
      district: 'Bengaluru East',
      lat: 13.0155,
      lng: 77.6775,
      aliases: ['RM Nagar'],
    ),
    NearbyLocation(
      name: 'CV Raman Nagar',
      district: 'Bengaluru East',
      lat: 12.9854,
      lng: 77.6638,
      aliases: ['C V Raman Nagar', 'Bagmane Tech Park'],
    ),
    NearbyLocation(
      name: 'Old Airport Road',
      district: 'Bengaluru East',
      lat: 12.9592,
      lng: 77.6578,
      aliases: ['HAL Old Airport Road', 'Kodihalli'],
    ),
    NearbyLocation(
      name: 'HAL',
      district: 'Bengaluru East',
      lat: 12.9585,
      lng: 77.6660,
      aliases: ['HAL Airport', 'Vimanapura'],
    ),
    NearbyLocation(
      name: 'Murugeshpalya',
      district: 'Bengaluru East',
      lat: 12.9562,
      lng: 77.6513,
      aliases: ['Murugesh Palya'],
    ),
    NearbyLocation(
      name: 'Jeevan Bima Nagar',
      district: 'Bengaluru East',
      lat: 12.9652,
      lng: 77.6537,
      aliases: ['JB Nagar', 'Jeevanbheema Nagar'],
    ),
    NearbyLocation(
      name: 'Tin Factory',
      district: 'Bengaluru East',
      lat: 12.9958,
      lng: 77.6606,
      aliases: ['Benniganahalli'],
    ),
    NearbyLocation(
      name: 'Banaswadi',
      district: 'Bengaluru East',
      lat: 13.0104,
      lng: 77.6531,
      aliases: ['Chikkabanaswadi', 'Dodda Banaswadi'],
    ),
    NearbyLocation(
      name: 'Kasturi Nagar',
      district: 'Bengaluru East',
      lat: 13.0033,
      lng: 77.6626,
      aliases: ['OMBR Layout'],
    ),
    NearbyLocation(
      name: 'Horamavu',
      district: 'Bengaluru East',
      lat: 13.0285,
      lng: 77.6615,
    ),
    NearbyLocation(
      name: 'Hennur',
      district: 'Bengaluru East',
      lat: 13.0385,
      lng: 77.6435,
      aliases: ['Hennur Cross', 'Hennur Main Road'],
    ),
    NearbyLocation(
      name: 'Kalyan Nagar',
      district: 'Bengaluru East',
      lat: 13.0221,
      lng: 77.6403,
    ),
    NearbyLocation(
      name: 'Kammanahalli',
      district: 'Bengaluru East',
      lat: 13.0159,
      lng: 77.6381,
    ),
    NearbyLocation(
      name: 'HRBR Layout',
      district: 'Bengaluru East',
      lat: 13.0218,
      lng: 77.6462,
      aliases: ['HRBR'],
    ),
    NearbyLocation(
      name: 'Nagavara',
      district: 'Bengaluru North',
      lat: 13.0422,
      lng: 77.6194,
      aliases: ['Nagawara'],
    ),
    NearbyLocation(
      name: 'Manyata Tech Park',
      district: 'Bengaluru North',
      lat: 13.0458,
      lng: 77.6203,
      aliases: ['Manyata', 'Embassy Manyata'],
    ),
    NearbyLocation(
      name: 'Thanisandra',
      district: 'Bengaluru North',
      lat: 13.0630,
      lng: 77.6345,
      aliases: ['Bhartiya City'],
    ),
    NearbyLocation(
      name: 'Jakkur',
      district: 'Bengaluru North',
      lat: 13.0762,
      lng: 77.6064,
      aliases: ['Jakkur Aerodrome'],
    ),
    NearbyLocation(
      name: 'Kogilu',
      district: 'Bengaluru North',
      lat: 13.1003,
      lng: 77.6128,
      aliases: ['Kogilu Cross'],
    ),
    NearbyLocation(
      name: 'Bagalur',
      district: 'Bengaluru North',
      lat: 13.1337,
      lng: 77.6744,
      aliases: ['Bagalur Cross'],
    ),
    NearbyLocation(
      name: 'Budigere Cross',
      district: 'Bengaluru East',
      lat: 13.0596,
      lng: 77.7435,
      aliases: ['Budigere'],
    ),
    NearbyLocation(
      name: 'Hoskote',
      district: 'Bengaluru Rural',
      lat: 13.0707,
      lng: 77.7981,
    ),

    // ── NORTH & AIRPORT CORRIDOR ────────────────────────────────────────────
    NearbyLocation(
      name: 'Hebbal',
      district: 'Bengaluru North',
      lat: 13.0358,
      lng: 77.5970,
      aliases: ['Hebbal Flyover', 'Esteem Mall'],
    ),
    NearbyLocation(
      name: 'Yelahanka',
      district: 'Bengaluru North',
      lat: 13.1007,
      lng: 77.5963,
    ),
    NearbyLocation(
      name: 'Yelahanka New Town',
      district: 'Bengaluru North',
      lat: 13.0968,
      lng: 77.5818,
    ),
    NearbyLocation(
      name: 'Sahakarnagar',
      district: 'Bengaluru North',
      lat: 13.0623,
      lng: 77.5871,
      aliases: ['Sahakar Nagar'],
    ),
    NearbyLocation(
      name: 'Kodigehalli',
      district: 'Bengaluru North',
      lat: 13.0604,
      lng: 77.5776,
      aliases: ['Byatarayanapura'],
    ),
    NearbyLocation(
      name: 'Vidyaranyapura',
      district: 'Bengaluru North',
      lat: 13.0766,
      lng: 77.5577,
    ),
    NearbyLocation(
      name: 'RT Nagar',
      district: 'Bengaluru North',
      lat: 13.0206,
      lng: 77.5979,
      aliases: ['R T Nagar', 'Ganganagar'],
    ),
    NearbyLocation(
      name: 'Sanjay Nagar',
      district: 'Bengaluru North',
      lat: 13.0345,
      lng: 77.5750,
      aliases: ['Sanjaynagar'],
    ),
    NearbyLocation(
      name: 'Mathikere',
      district: 'Bengaluru North',
      lat: 13.0334,
      lng: 77.5568,
      aliases: ['MS Ramaiah'],
    ),
    NearbyLocation(
      name: 'Malleswaram',
      district: 'Bengaluru North',
      lat: 13.0068,
      lng: 77.5692,
      aliases: ['Malleshwaram', 'Mantri Square'],
    ),
    NearbyLocation(
      name: 'Sadashivanagar',
      district: 'Bengaluru North',
      lat: 13.0080,
      lng: 77.5799,
      aliases: ['Sadashiva Nagar', 'Mekhri Circle'],
    ),
    NearbyLocation(
      name: 'Yeshwanthpur',
      district: 'Bengaluru North',
      lat: 13.0250,
      lng: 77.5498,
      aliases: ['Yesvantpur', 'YPR', 'Orion Mall'],
    ),
    NearbyLocation(
      name: 'Peenya',
      district: 'Bengaluru North',
      lat: 13.0285,
      lng: 77.5197,
      aliases: ['Peenya Industrial Area'],
    ),
    NearbyLocation(
      name: 'Jalahalli',
      district: 'Bengaluru North',
      lat: 13.0472,
      lng: 77.5471,
      aliases: ['Jalahalli Cross'],
    ),
    NearbyLocation(
      name: 'Dasarahalli',
      district: 'Bengaluru North',
      lat: 13.0439,
      lng: 77.5126,
      aliases: ['T Dasarahalli'],
    ),
    NearbyLocation(
      name: 'Hesaraghatta',
      district: 'Bengaluru North',
      lat: 13.1391,
      lng: 77.4793,
    ),
    NearbyLocation(
      name: 'Devanahalli',
      district: 'Bengaluru Rural',
      lat: 13.2470,
      lng: 77.7138,
    ),
    NearbyLocation(
      name: 'Kempegowda International Airport',
      district: 'Bengaluru Rural',
      lat: 13.1986,
      lng: 77.7066,
      aliases: ['KIA', 'BLR', 'Bangalore Airport', 'Bengaluru Airport', 'Kempegowda Airport', 'KIAL'],
    ),
    NearbyLocation(
      name: 'Chikkajala',
      district: 'Bengaluru North',
      lat: 13.1669,
      lng: 77.6305,
      aliases: ['Sadahalli Gate'],
    ),
    NearbyLocation(
      name: 'Doddaballapur Road',
      district: 'Bengaluru Rural',
      lat: 13.1536,
      lng: 77.5706,
      aliases: ['Doddaballapur', 'Rajanukunte'],
    ),

    // ── WEST & SOUTH-WEST ───────────────────────────────────────────────────
    NearbyLocation(
      name: 'Rajajinagar',
      district: 'Bengaluru West',
      lat: 12.9982,
      lng: 77.5530,
      aliases: ['Rajaji Nagar', 'Dr Rajkumar Road'],
    ),
    NearbyLocation(
      name: 'Vijayanagar',
      district: 'Bengaluru West',
      lat: 12.9719,
      lng: 77.5327,
      aliases: ['Vijaya Nagar', 'Attiguppe'],
    ),
    NearbyLocation(
      name: 'Basaveshwaranagar',
      district: 'Bengaluru West',
      lat: 12.9896,
      lng: 77.5378,
      aliases: ['Basaveshwara Nagar'],
    ),
    NearbyLocation(
      name: 'Nagarbhavi',
      district: 'Bengaluru West',
      lat: 12.9616,
      lng: 77.5094,
      aliases: ['Nagarabhavi'],
    ),
    NearbyLocation(
      name: 'Chandra Layout',
      district: 'Bengaluru West',
      lat: 12.9579,
      lng: 77.5273,
    ),
    NearbyLocation(
      name: 'Mahalakshmi Layout',
      district: 'Bengaluru West',
      lat: 13.0124,
      lng: 77.5453,
    ),
    NearbyLocation(
      name: 'Nandini Layout',
      district: 'Bengaluru West',
      lat: 13.0176,
      lng: 77.5343,
    ),
    NearbyLocation(
      name: 'Magadi Road',
      district: 'Bengaluru West',
      lat: 12.9776,
      lng: 77.5432,
      aliases: ['Tollgate'],
    ),
    NearbyLocation(
      name: 'Mysore Road',
      district: 'Bengaluru West',
      lat: 12.9522,
      lng: 77.5317,
      aliases: ['Mysuru Road', 'Satellite Bus Stand'],
    ),
    NearbyLocation(
      name: 'Nayandahalli',
      district: 'Bengaluru West',
      lat: 12.9441,
      lng: 77.5236,
    ),
    NearbyLocation(
      name: 'Rajarajeshwari Nagar',
      district: 'Bengaluru South-West',
      lat: 12.9173,
      lng: 77.5210,
      aliases: ['RR Nagar', 'R R Nagar', 'Global Village'],
    ),
    NearbyLocation(
      name: 'Kengeri',
      district: 'Bengaluru South-West',
      lat: 12.9087,
      lng: 77.4828,
    ),
    NearbyLocation(
      name: 'Kengeri Satellite Town',
      district: 'Bengaluru South-West',
      lat: 12.9154,
      lng: 77.4793,
      aliases: ['Kengeri Upanagara'],
    ),
    NearbyLocation(
      name: 'Bidadi',
      district: 'Bengaluru Rural',
      lat: 12.7975,
      lng: 77.3849,
    ),
    NearbyLocation(
      name: 'Nelamangala',
      district: 'Bengaluru Rural',
      lat: 13.0996,
      lng: 77.3948,
    ),
    NearbyLocation(
      name: 'Sunkadakatte',
      district: 'Bengaluru West',
      lat: 12.9935,
      lng: 77.5005,
    ),
    NearbyLocation(
      name: 'Kamakshipalya',
      district: 'Bengaluru West',
      lat: 12.9845,
      lng: 77.5231,
    ),
    NearbyLocation(
      name: 'Chamarajpet',
      district: 'Bengaluru West',
      lat: 12.9587,
      lng: 77.5618,
      aliases: ['Chamrajpet'],
    ),
    NearbyLocation(
      name: 'Chickpet',
      district: 'Bengaluru West',
      lat: 12.9693,
      lng: 77.5772,
      aliases: ['Chikpete'],
    ),
    NearbyLocation(
      name: 'KR Market',
      district: 'Bengaluru West',
      lat: 12.9636,
      lng: 77.5758,
      aliases: ['K R Market', 'Kalasipalya'],
    ),
    NearbyLocation(
      name: 'City Market',
      district: 'Bengaluru West',
      lat: 12.9648,
      lng: 77.5762,
    ),
    NearbyLocation(
      name: 'Cottonpet',
      district: 'Bengaluru West',
      lat: 12.9718,
      lng: 77.5685,
    ),
    NearbyLocation(
      name: 'Okalipuram',
      district: 'Bengaluru West',
      lat: 12.9818,
      lng: 77.5665,
    ),
    NearbyLocation(
      name: 'Seshadripuram',
      district: 'Bengaluru West',
      lat: 12.9891,
      lng: 77.5765,
    ),
  ];

  // ───────────────────────────────────────────────────────────────────────────
  // Haversine Distance Formula in Kilometers
  // ───────────────────────────────────────────────────────────────────────────
  static double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double p = 0.017453292519943295; // Math.PI / 180
    final double a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * R * asin... 12742 = Diameter of Earth in km
  }

  static NearbyLocation? _findOfflineMatch(String cleanQuery) {
    // 1. Exact match on canonical name or aliases
    for (final loc in _db) {
      if (loc.name.toLowerCase() == cleanQuery ||
          loc.aliases.any((a) => a.toLowerCase() == cleanQuery)) {
        return loc;
      }
    }

    // 2. Prefix match on canonical name or aliases
    for (final loc in _db) {
      if (loc.name.toLowerCase().startsWith(cleanQuery) ||
          loc.aliases.any((a) => a.toLowerCase().startsWith(cleanQuery))) {
        return loc;
      }
    }

    // 3. Partial match (contains) on canonical name or aliases
    for (final loc in _db) {
      final nameLower = loc.name.toLowerCase();
      if (nameLower.contains(cleanQuery) ||
          cleanQuery.contains(nameLower) ||
          loc.aliases.any((a) {
            final aliasLower = a.toLowerCase();
            return aliasLower.contains(cleanQuery) || cleanQuery.contains(aliasLower);
          })) {
        return loc;
      }
    }

    return null;
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Search Method: Offline First -> Online OSM Fallback (Both 100% Free!)
  // ───────────────────────────────────────────────────────────────────────────
  static Future<List<NearbyLocation>> getNearby(String query, {int limit = 15}) async {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty || cleanQuery.length < 3) return [];

    // Step 1: Check Offline DB for exact, prefix, or partial match (name + aliases)
    final centerPoint = _findOfflineMatch(cleanQuery);

    // Step 2: If found in Offline DB, calculate nearby areas instantly (0ms!)
    if (centerPoint != null) {
      return _computeNearbyFromPoint(
        centerPoint.lat,
        centerPoint.lng,
        excludeName: centerPoint.name,
        limit: limit,
      );
    }

    // Step 3: If NOT in Offline DB, use Free OpenStreetMap Nominatim API (Online Fallback)
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent("$cleanQuery, Bengaluru, Karnataka, India")}&format=json&limit=1',
      );
      final response = await http.get(uri, headers: {
        'User-Agent': 'SikkithuApp/1.0',
      }).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);
        if (data.isNotEmpty) {
          final lat = double.tryParse(data[0]['lat'].toString());
          final lon = double.tryParse(data[0]['lon'].toString());
          if (lat != null && lon != null) {
            return _computeNearbyFromPoint(lat, lon, excludeName: cleanQuery, limit: limit);
          }
        }
      }
    } catch (_) {}

    return [];
  }

  static List<NearbyLocation> _computeNearbyFromPoint(
    double lat,
    double lng, {
    required String excludeName,
    int limit = 15,
  }) {
    final results = <NearbyLocation>[];
    final excludeLower = excludeName.toLowerCase();

    for (final loc in _db) {
      if (loc.name.toLowerCase() == excludeLower) continue;

      final dist = calculateDistance(lat, lng, loc.lat, loc.lng);
      // Include places within reasonable radius (up to 40 km for Bengaluru metro & surrounding hubs)
      if (dist <= 40.0) {
        results.add(loc.withDistance(dist));
      }
    }

    // Sort by distance ascending
    results.sort((a, b) => (a.distanceKm ?? 999).compareTo(b.distanceKm ?? 999));

    return results.take(limit).toList();
  }
}
