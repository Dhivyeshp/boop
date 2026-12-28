import Foundation

/// Big cities that time zones aren't named after, by the zone they are in.
enum Cities {
    static let all: [(name: String, zone: String)] = byZone.flatMap { zone, names in
        names.split(separator: ",").map { (String($0).trimmingCharacters(in: .whitespaces), zone) }
    }

    private static let byZone: KeyValuePairs = [
        "America/New_York": """
            Atlanta, Baltimore, Boston, Buffalo, Charlotte, Cincinnati, Cleveland, Columbus, Fort Lauderdale, Jacksonville, Miami, Newark, Norfolk (Virginia), Orlando, \
            Philadelphia, Pittsburgh, Providence, Raleigh, Richmond, Savannah, Tampa, Washington DC
            """,
        "America/Chicago": """
            Austin, Birmingham (Alabama), Dallas, Des Moines, Fort Worth, Houston, Kansas City, Little Rock, Madison, Memphis, Milwaukee, Minneapolis, Nashville, \
            New Orleans, Oklahoma City, Omaha, Plano, San Antonio, St. Louis, Tulsa, Wichita
            """,
        "America/Denver": "Albuquerque, Colorado Springs, El Paso, Salt Lake City, Santa Fe",
        "America/Phoenix": "Mesa, Scottsdale, Tempe, Tucson",
        "America/Los_Angeles": """
            Anaheim, Bakersfield, Fresno, Irvine, Las Vegas, Long Beach, Oakland, Palo Alto, Portland, Reno, Sacramento, San Diego, San Francisco, San Jose, \
            Santa Barbara, Seattle, Spokane, Tacoma
            """,
        "America/Toronto": "Hamilton, Montreal, Ottawa, Quebec City",
        "America/Edmonton": "Calgary",
        "America/Vancouver": "Surrey, Victoria",
        "America/Mexico_City": "Guadalajara, Puebla",
        "America/Bogota": "Cali, Medellin",
        "America/Guayaquil": "Quito",
        "America/Sao_Paulo": "Belo Horizonte, Brasilia, Curitiba, Florianopolis, Porto Alegre, Rio de Janeiro",
        "America/Santiago": "Valparaiso",
        "Europe/London": "Birmingham, Bristol, Cambridge, Cardiff, Edinburgh, Glasgow, Leeds, Liverpool, Manchester, Oxford",
        "Europe/Dublin": "Cork, Galway",
        "Europe/Lisbon": "Porto",
        "Europe/Madrid": "Barcelona, Bilbao, Malaga, Seville, Valencia",
        "Europe/Paris": "Bordeaux, Lille, Lyon, Marseille, Nice, Toulouse",
        "Europe/Amsterdam": "Eindhoven, Rotterdam, The Hague, Utrecht",
        "Europe/Brussels": "Antwerp, Ghent",
        "Europe/Berlin": "Cologne, Dortmund, Dresden, Dusseldorf, Frankfurt, Hamburg, Leipzig, Munich, Nuremberg, Stuttgart",
        "Europe/Zurich": "Basel, Bern, Geneva, Lausanne",
        "Europe/Vienna": "Graz, Salzburg",
        "Europe/Rome": "Bologna, Florence, Milan, Naples, Palermo, Turin, Venice",
        "Europe/Warsaw": "Gdansk, Krakow, Wroclaw",
        "Europe/Stockholm": "Gothenburg, Malmo",
        "Europe/Oslo": "Bergen",
        "Europe/Athens": "Thessaloniki",
        "Europe/Istanbul": "Ankara, Izmir",
        "Europe/Moscow": "Saint Petersburg",
        "Africa/Lagos": "Abuja",
        "Africa/Cairo": "Alexandria",
        "Africa/Casablanca": "Marrakesh, Rabat",
        "Africa/Johannesburg": "Cape Town, Durban, Pretoria",
        "Asia/Jerusalem": "Haifa, Tel Aviv",
        "Asia/Riyadh": "Jeddah, Mecca, Medina",
        "Asia/Dubai": "Abu Dhabi, Sharjah",
        "Asia/Karachi": "Islamabad, Lahore",
        "Asia/Kolkata": """
            Ahmedabad, Bangalore, Bengaluru, Chennai, Coimbatore, Delhi, Goa, Hyderabad, Jaipur, Kochi, Lucknow, Madurai, Mumbai, New Delhi, Pune, Surat
            """,
        "Asia/Dhaka": "Chittagong",
        "Asia/Bangkok": "Chiang Mai, Phuket",
        "Asia/Ho_Chi_Minh": "Da Nang, Hanoi",
        "Asia/Makassar": "Bali",
        "Asia/Manila": "Cebu, Quezon City",
        "Asia/Shanghai": "Beijing, Chengdu, Guangzhou, Hangzhou, Nanjing, Shenzhen, Tianjin, Wuhan, Xi'an",
        "Asia/Taipei": "Kaohsiung",
        "Asia/Seoul": "Busan, Incheon",
        "Asia/Tokyo": "Fukuoka, Hiroshima, Kobe, Kyoto, Nagoya, Osaka, Sapporo, Yokohama",
        "Australia/Sydney": "Canberra, Newcastle",
        "Australia/Brisbane": "Cairns, Gold Coast",
        "Pacific/Auckland": "Christchurch, Queenstown, Wellington",
    ]
}
