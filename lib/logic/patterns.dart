import 'package:flutter/material.dart';

/// Original vector drawings & cartoon character silhouettes (no emojis).
enum CustomMaskShape {
  none,
  crown,
  butterfly,
  fish,
  apple,
  tree,
  robot,
  elephant,
  bird,
  atSign,
  abcLetters,
  whale,
  cactus,
  guitar,
  catFace,
  bearFace,
  bunnyFace,
  owl,
  penguin,
  octopus,
  ghost,
  alien,
  duck,
  fox,
  dino,
  castle,
  sailboat,
  mushroom,
  rocket,
  heart,
  star,
  umbrella,
}

/// Metadata for a single level pattern.
class PatternSpec {
  const PatternSpec({
    required this.level,
    required this.name,
    required this.icon,
    required this.columns,
    required this.difficulty,
    this.rows,
    this.customShape = CustomMaskShape.none,
  });

  final int level;
  final String name;
  final IconData icon;
  final int columns;
  final int? rows;
  final String difficulty;
  final CustomMaskShape customShape;
}

/// All 250 level patterns in exact order (Levels 1 to 250).
const List<PatternSpec> kLevelPatterns = [
  // Basic shapes (1-29)
  PatternSpec(level: 1, name: 'Favorite', icon: Icons.favorite, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 2, name: 'Star', icon: Icons.star, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 3, name: 'Circle', icon: Icons.circle, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 4, name: 'Square', icon: Icons.square, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 5, name: 'Hexagon', icon: Icons.hexagon, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 6, name: 'Pentagon', icon: Icons.pentagon, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 7, name: 'Diamond', icon: Icons.diamond, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 8, name: 'Change History', icon: Icons.change_history, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 9, name: 'Shield', icon: Icons.shield, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 10, name: 'Bolt', icon: Icons.bolt, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 11, name: 'Water Drop', icon: Icons.water_drop, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 12, name: 'Cloud', icon: Icons.cloud, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 13, name: 'Nightlight', icon: Icons.nightlight, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 14, name: 'Wb Sunny', icon: Icons.wb_sunny, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 15, name: 'Ac Unit', icon: Icons.ac_unit, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 16, name: 'Local Fire Department', icon: Icons.local_fire_department, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 17, name: 'Bookmark', icon: Icons.bookmark, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 18, name: 'Location On', icon: Icons.location_on, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 19, name: 'Lens Blur', icon: Icons.lens_blur, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 20, name: 'Brightness 5', icon: Icons.brightness_5, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 21, name: 'New Releases', icon: Icons.new_releases, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 22, name: 'Verified', icon: Icons.verified, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 23, name: 'Extension', icon: Icons.extension, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 24, name: 'Interests', icon: Icons.interests, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 25, name: 'Category', icon: Icons.category, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 26, name: 'Token', icon: Icons.token, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 27, name: 'All Inclusive', icon: Icons.all_inclusive, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 28, name: 'Join Full', icon: Icons.join_full, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 29, name: 'Spoke', icon: Icons.spoke, columns: 16, difficulty: 'Easy'),

  // Nature aur janwar (30-58)
  PatternSpec(level: 30, name: 'Pets', icon: Icons.pets, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 31, name: 'Cruelty Free', icon: Icons.cruelty_free, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 32, name: 'Emoji Nature', icon: Icons.emoji_nature, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 33, name: 'Bug Report', icon: Icons.bug_report, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 34, name: 'Eco', icon: Icons.eco, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 35, name: 'Spa', icon: Icons.spa, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 36, name: 'Local Florist', icon: Icons.local_florist, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 37, name: 'Park', icon: Icons.park, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 38, name: 'Forest', icon: Icons.forest, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 39, name: 'Grass', icon: Icons.grass, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 40, name: 'Yard', icon: Icons.yard, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 41, name: 'Terrain', icon: Icons.terrain, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 42, name: 'Landscape', icon: Icons.landscape, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 43, name: 'Waves', icon: Icons.waves, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 44, name: 'Tsunami', icon: Icons.tsunami, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 45, name: 'Volcano', icon: Icons.volcano, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 46, name: 'Flare', icon: Icons.flare, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 47, name: 'Filter Vintage', icon: Icons.filter_vintage, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 48, name: 'Pest Control', icon: Icons.pest_control, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 49, name: 'Pest Control Rodent', icon: Icons.pest_control_rodent, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 50, name: 'Flutter Dash', icon: Icons.flutter_dash, columns: 16, difficulty: 'Easy'),
  PatternSpec(level: 51, name: 'Egg', icon: Icons.egg, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 52, name: 'Compost', icon: Icons.compost, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 53, name: 'Energy Savings Leaf', icon: Icons.energy_savings_leaf, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 54, name: 'Thunderstorm', icon: Icons.thunderstorm, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 55, name: 'Tornado', icon: Icons.tornado, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 56, name: 'Cyclone', icon: Icons.cyclone, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 57, name: 'Severe Cold', icon: Icons.severe_cold, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 58, name: 'Wb Twilight', icon: Icons.wb_twilight, columns: 20, difficulty: 'Medium'),

  // Khana peena (59-88)
  PatternSpec(level: 59, name: 'Local Cafe', icon: Icons.local_cafe, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 60, name: 'Coffee Maker', icon: Icons.coffee_maker, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 61, name: 'Local Pizza', icon: Icons.local_pizza, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 62, name: 'Cake', icon: Icons.cake, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 63, name: 'Icecream', icon: Icons.icecream, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 64, name: 'Cookie', icon: Icons.cookie, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 65, name: 'Lunch Dining', icon: Icons.lunch_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 66, name: 'Ramen Dining', icon: Icons.ramen_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 67, name: 'Local Bar', icon: Icons.local_bar, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 68, name: 'Wine Bar', icon: Icons.wine_bar, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 69, name: 'Sports Bar', icon: Icons.sports_bar, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 70, name: 'Liquor', icon: Icons.liquor, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 71, name: 'Bakery Dining', icon: Icons.bakery_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 72, name: 'Breakfast Dining', icon: Icons.breakfast_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 73, name: 'Dinner Dining', icon: Icons.dinner_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 74, name: 'Set Meal', icon: Icons.set_meal, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 75, name: 'Rice Bowl', icon: Icons.rice_bowl, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 76, name: 'Soup Kitchen', icon: Icons.soup_kitchen, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 77, name: 'Kebab Dining', icon: Icons.kebab_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 78, name: 'Emoji Food Beverage', icon: Icons.emoji_food_beverage, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 79, name: 'Local Drink', icon: Icons.local_drink, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 80, name: 'Blender', icon: Icons.blender, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 81, name: 'Kitchen', icon: Icons.kitchen, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 82, name: 'Restaurant', icon: Icons.restaurant, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 83, name: 'Flatware', icon: Icons.flatware, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 84, name: 'Outdoor Grill', icon: Icons.outdoor_grill, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 85, name: 'Microwave', icon: Icons.microwave, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 86, name: 'Tapas', icon: Icons.tapas, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 87, name: 'Brunch Dining', icon: Icons.brunch_dining, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 88, name: 'Fastfood', icon: Icons.fastfood, columns: 20, difficulty: 'Medium'),

  // Safar (89-118)
  PatternSpec(level: 89, name: 'Flight', icon: Icons.flight, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 90, name: 'Rocket', icon: Icons.rocket, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 91, name: 'Rocket Launch', icon: Icons.rocket_launch, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 92, name: 'Directions Car', icon: Icons.directions_car, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 93, name: 'Directions Bus', icon: Icons.directions_bus, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 94, name: 'Train', icon: Icons.train, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 95, name: 'Tram', icon: Icons.tram, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 96, name: 'Subway', icon: Icons.subway, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 97, name: 'Local Shipping', icon: Icons.local_shipping, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 98, name: 'Two Wheeler', icon: Icons.two_wheeler, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 99, name: 'Pedal Bike', icon: Icons.pedal_bike, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 100, name: 'Electric Scooter', icon: Icons.electric_scooter, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 101, name: 'Sailing', icon: Icons.sailing, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 102, name: 'Directions Boat', icon: Icons.directions_boat, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 103, name: 'Anchor', icon: Icons.anchor, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 104, name: 'Agriculture', icon: Icons.agriculture, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 105, name: 'Local Taxi', icon: Icons.local_taxi, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 106, name: 'Airport Shuttle', icon: Icons.airport_shuttle, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 107, name: 'Rv Hookup', icon: Icons.rv_hookup, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 108, name: 'Snowmobile', icon: Icons.snowmobile, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 109, name: 'Paragliding', icon: Icons.paragliding, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 110, name: 'Luggage', icon: Icons.luggage, columns: 20, difficulty: 'Medium'),
  PatternSpec(level: 111, name: 'Traffic', icon: Icons.traffic, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 112, name: 'Map', icon: Icons.map, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 113, name: 'Explore', icon: Icons.explore, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 114, name: 'Public', icon: Icons.public, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 115, name: 'Signpost', icon: Icons.signpost, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 116, name: 'Fork Right', icon: Icons.fork_right, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 117, name: 'Roundabout Left', icon: Icons.roundabout_left, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 118, name: 'Local Gas Station', icon: Icons.local_gas_station, columns: 26, difficulty: 'Hard'),

  // Ghar aur imaratein (119-153)
  PatternSpec(level: 119, name: 'Home', icon: Icons.home, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 120, name: 'Cottage', icon: Icons.cottage, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 121, name: 'Cabin', icon: Icons.cabin, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 122, name: 'Apartment', icon: Icons.apartment, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 123, name: 'Castle', icon: Icons.castle, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 124, name: 'Church', icon: Icons.church, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 125, name: 'Mosque', icon: Icons.mosque, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 126, name: 'Synagogue', icon: Icons.synagogue, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 127, name: 'Temple Hindu', icon: Icons.temple_hindu, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 128, name: 'Temple Buddhist', icon: Icons.temple_buddhist, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 129, name: 'Fort', icon: Icons.fort, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 130, name: 'Villa', icon: Icons.villa, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 131, name: 'Store', icon: Icons.store, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 132, name: 'Storefront', icon: Icons.storefront, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 133, name: 'Factory', icon: Icons.factory, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 134, name: 'Warehouse', icon: Icons.warehouse, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 135, name: 'School', icon: Icons.school, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 136, name: 'Account Balance', icon: Icons.account_balance, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 137, name: 'Stadium', icon: Icons.stadium, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 138, name: 'Museum', icon: Icons.museum, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 139, name: 'Festival', icon: Icons.festival, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 140, name: 'Attractions', icon: Icons.attractions, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 141, name: 'Bed', icon: Icons.bed, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 142, name: 'Chair', icon: Icons.chair, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 143, name: 'Weekend', icon: Icons.weekend, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 144, name: 'Light', icon: Icons.light, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 145, name: 'Bathtub', icon: Icons.bathtub, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 146, name: 'Shower', icon: Icons.shower, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 147, name: 'Door Front Door', icon: Icons.door_front_door, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 148, name: 'Deck', icon: Icons.deck, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 149, name: 'Fireplace', icon: Icons.fireplace, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 150, name: 'Garage', icon: Icons.garage, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 151, name: 'Gite', icon: Icons.gite, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 152, name: 'Bungalow', icon: Icons.bungalow, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 153, name: 'Holiday Village', icon: Icons.holiday_village, columns: 26, difficulty: 'Hard'),

  // Khel (154-183)
  PatternSpec(level: 154, name: 'Sports Soccer', icon: Icons.sports_soccer, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 155, name: 'Sports Basketball', icon: Icons.sports_basketball, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 156, name: 'Sports Tennis', icon: Icons.sports_tennis, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 157, name: 'Sports Cricket', icon: Icons.sports_cricket, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 158, name: 'Sports Baseball', icon: Icons.sports_baseball, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 159, name: 'Sports Football', icon: Icons.sports_football, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 160, name: 'Sports Golf', icon: Icons.sports_golf, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 161, name: 'Sports Hockey', icon: Icons.sports_hockey, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 162, name: 'Sports Volleyball', icon: Icons.sports_volleyball, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 163, name: 'Sports Rugby', icon: Icons.sports_rugby, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 164, name: 'Sports Mma', icon: Icons.sports_mma, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 165, name: 'Sports Motorsports', icon: Icons.sports_motorsports, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 166, name: 'Sports Handball', icon: Icons.sports_handball, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 167, name: 'Sports Kabaddi', icon: Icons.sports_kabaddi, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 168, name: 'Fitness Center', icon: Icons.fitness_center, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 169, name: 'Pool', icon: Icons.pool, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 170, name: 'Surfing', icon: Icons.surfing, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 171, name: 'Skateboarding', icon: Icons.skateboarding, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 172, name: 'Snowboarding', icon: Icons.snowboarding, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 173, name: 'Downhill Skiing', icon: Icons.downhill_skiing, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 174, name: 'Kayaking', icon: Icons.kayaking, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 175, name: 'Hiking', icon: Icons.hiking, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 176, name: 'Self Improvement', icon: Icons.self_improvement, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 177, name: 'Directions Run', icon: Icons.directions_run, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 178, name: 'Emoji Events', icon: Icons.emoji_events, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 179, name: 'Military Tech', icon: Icons.military_tech, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 180, name: 'Casino', icon: Icons.casino, columns: 26, difficulty: 'Hard'),
  PatternSpec(level: 181, name: 'Sports Esports', icon: Icons.sports_esports, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 182, name: 'Toys', icon: Icons.toys, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 183, name: 'Smart Toy', icon: Icons.smart_toy, columns: 32, difficulty: 'Super Hard'),

  // Technology (184-212)
  PatternSpec(level: 184, name: 'Smartphone', icon: Icons.smartphone, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 185, name: 'Laptop Mac', icon: Icons.laptop_mac, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 186, name: 'Desktop Windows', icon: Icons.desktop_windows, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 187, name: 'Keyboard', icon: Icons.keyboard, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 188, name: 'Mouse', icon: Icons.mouse, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 189, name: 'Headphones', icon: Icons.headphones, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 190, name: 'Watch', icon: Icons.watch, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 191, name: 'Camera Alt', icon: Icons.camera_alt, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 192, name: 'Videocam', icon: Icons.videocam, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 193, name: 'Tv', icon: Icons.tv, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 194, name: 'Radio', icon: Icons.radio, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 195, name: 'Speaker', icon: Icons.speaker, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 196, name: 'Mic', icon: Icons.mic, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 197, name: 'Print', icon: Icons.print, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 198, name: 'Router', icon: Icons.router, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 199, name: 'Memory', icon: Icons.memory, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 200, name: 'Sd Card', icon: Icons.sd_card, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 201, name: 'Usb', icon: Icons.usb, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 202, name: 'Battery Full', icon: Icons.battery_full, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 203, name: 'Power', icon: Icons.power, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 204, name: 'Lightbulb', icon: Icons.lightbulb, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 205, name: 'Wifi', icon: Icons.wifi, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 206, name: 'Bluetooth', icon: Icons.bluetooth, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 207, name: 'Satellite Alt', icon: Icons.satellite_alt, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 208, name: 'Cast', icon: Icons.cast, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 209, name: 'Videogame Asset', icon: Icons.videogame_asset, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 210, name: 'Calculate', icon: Icons.calculate, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 211, name: 'Phone In Talk', icon: Icons.phone_in_talk, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 212, name: 'Earbuds', icon: Icons.earbuds, columns: 32, difficulty: 'Super Hard'),

  // Auzaar aur cheezein (213-243)
  PatternSpec(level: 213, name: 'Build', icon: Icons.build, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 214, name: 'Handyman', icon: Icons.handyman, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 215, name: 'Construction', icon: Icons.construction, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 216, name: 'Hardware', icon: Icons.hardware, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 217, name: 'Plumbing', icon: Icons.plumbing, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 218, name: 'Carpenter', icon: Icons.carpenter, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 219, name: 'Content Cut', icon: Icons.content_cut, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 220, name: 'Brush', icon: Icons.brush, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 221, name: 'Palette', icon: Icons.palette, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 222, name: 'Format Paint', icon: Icons.format_paint, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 223, name: 'Edit', icon: Icons.edit, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 224, name: 'Straighten', icon: Icons.straighten, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 225, name: 'Square Foot', icon: Icons.square_foot, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 226, name: 'Architecture', icon: Icons.architecture, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 227, name: 'Science', icon: Icons.science, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 228, name: 'Biotech', icon: Icons.biotech, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 229, name: 'Vaccines', icon: Icons.vaccines, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 230, name: 'Medication', icon: Icons.medication, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 231, name: 'Medical Services', icon: Icons.medical_services, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 232, name: 'Key', icon: Icons.key, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 233, name: 'Lock', icon: Icons.lock, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 234, name: 'Lock Open', icon: Icons.lock_open, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 235, name: 'Umbrella', icon: Icons.umbrella, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 236, name: 'Shopping Bag', icon: Icons.shopping_bag, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 237, name: 'Shopping Cart', icon: Icons.shopping_cart, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 238, name: 'Shopping Basket', icon: Icons.shopping_basket, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 239, name: 'Redeem', icon: Icons.redeem, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 240, name: 'Inventory 2', icon: Icons.inventory_2, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 241, name: 'Backpack', icon: Icons.backpack, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 242, name: 'Work', icon: Icons.work, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 243, name: 'Hourglass Full', icon: Icons.hourglass_full, columns: 32, difficulty: 'Super Hard'),

  // Symbols aur ehsaas (244-250)
  PatternSpec(level: 244, name: 'Notifications', icon: Icons.notifications, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 245, name: 'Alarm', icon: Icons.alarm, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 246, name: 'Timer', icon: Icons.timer, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 247, name: 'Schedule', icon: Icons.schedule, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 248, name: 'Music Note', icon: Icons.music_note, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 249, name: 'Audiotrack', icon: Icons.audiotrack, columns: 32, difficulty: 'Super Hard'),
  PatternSpec(level: 250, name: 'Piano', icon: Icons.piano, columns: 32, difficulty: 'Super Hard'),
];

PatternSpec patternForLevel(int levelNumber) {
  final idx = (levelNumber - 1).clamp(0, kLevelPatterns.length - 1);
  return kLevelPatterns[idx];
}

/// Deterministically mixes patterns within each difficulty tier (Easy 1-50,
/// Medium 51-110, Hard 111-180, Super Hard 181-250) so consecutive levels
/// alternate across shapes, nature, travel, food, buildings, sports, and tech.
PatternSpec mixedPatternForLevel(int levelNumber) {
  final safeLevel = levelNumber.clamp(1, kLevelPatterns.length);
  if (safeLevel == 1) return kLevelPatterns[0]; // Favorite (Heart) first
  if (safeLevel == 2) return kLevelPatterns[1]; // Star second

  return _mixedPatterns[safeLevel - 1];
}

final List<PatternSpec> _mixedPatterns = _buildMixedPatterns();

List<PatternSpec> _buildMixedPatterns() {
  final easy = kLevelPatterns.sublist(0, 50);
  final medium = kLevelPatterns.sublist(50, 110);
  final hard = kLevelPatterns.sublist(110, 180);
  final superHard = kLevelPatterns.sublist(180, 250);

  List<PatternSpec> interleave(List<PatternSpec> tier, int stride) {
    final result = <PatternSpec>[];
    final used = List<bool>.filled(tier.length, false);
    for (var offset = 0; offset < stride; offset++) {
      for (var i = offset; i < tier.length; i += stride) {
        if (!used[i]) {
          used[i] = true;
          result.add(tier[i]);
        }
      }
    }
    return result;
  }

  // Featured early levels mixing classic silhouettes (Heart, Star, Butterfly,
  // Tree, Dove, Elephant, Fish, Apple, Cactus, etc.) using unique entries from
  // kLevelPatterns so all 250 levels remain a 1-to-1 permutation.
  final featuredIndices = <int, CustomMaskShape>{
    0: CustomMaskShape.none, // 1: Favorite (Heart)
    1: CustomMaskShape.none, // 2: Star
    31: CustomMaskShape.butterfly, // Emoji Nature -> Butterfly
    36: CustomMaskShape.tree, // Park -> Tree
    49: CustomMaskShape.bird, // Flutter Dash -> Dove
    29: CustomMaskShape.elephant, // Pets -> Elephant
    42: CustomMaskShape.whale, // Waves -> Whale
    33: CustomMaskShape.apple, // Eco -> Apple
    34: CustomMaskShape.cactus, // Spa -> Cactus
    9: CustomMaskShape.none, // Bolt
    11: CustomMaskShape.none, // Cloud
    14: CustomMaskShape.none, // Ac Unit
    15: CustomMaskShape.none, // Local Fire Department
  };

  final signatureEasy = <PatternSpec>[
    for (final entry in featuredIndices.entries)
      PatternSpec(
        level: easy[entry.key].level,
        name: easy[entry.key].name,
        icon: easy[entry.key].icon,
        columns: easy[entry.key].columns,
        difficulty: easy[entry.key].difficulty,
        customShape: entry.value,
      ),
  ];

  final remainingEasy = <PatternSpec>[
    for (var i = 0; i < easy.length; i++)
      if (!featuredIndices.containsKey(i)) easy[i],
  ];

  final easyRest = interleave(remainingEasy, 5);
  final raw = [
    ...signatureEasy,
    ...easyRest,
    ...interleave(medium, 6),
    ...interleave(hard, 7),
    ...interleave(superHard, 7),
  ];

  // Cartoon characters & original drawings cycled across levels 5..250.
  const customShapes = <CustomMaskShape>[
    CustomMaskShape.catFace,
    CustomMaskShape.butterfly,
    CustomMaskShape.rocket,
    CustomMaskShape.bearFace,
    CustomMaskShape.tree,
    CustomMaskShape.owl,
    CustomMaskShape.crown,
    CustomMaskShape.penguin,
    CustomMaskShape.castle,
    CustomMaskShape.bunnyFace,
    CustomMaskShape.sailboat,
    CustomMaskShape.octopus,
    CustomMaskShape.mushroom,
    CustomMaskShape.ghost,
    CustomMaskShape.dino,
    CustomMaskShape.fox,
    CustomMaskShape.whale,
    CustomMaskShape.alien,
    CustomMaskShape.duck,
    CustomMaskShape.elephant,
    CustomMaskShape.heart,
    CustomMaskShape.star,
    CustomMaskShape.fish,
    CustomMaskShape.apple,
    CustomMaskShape.bird,
    CustomMaskShape.cactus,
    CustomMaskShape.guitar,
    CustomMaskShape.robot,
    CustomMaskShape.umbrella,
  ];

  // Apply progressive grid sizes for Levels 1..199 (3x3 up to 30x30),
  // and full-screen portrait rectangular grids for Levels 200..250.
  return [
    for (var i = 0; i < raw.length; i++)
      PatternSpec(
        level: raw[i].level,
        name: (i + 1) >= 200
            ? 'Full Grid'
            : (i + 1) >= 5
                ? _shapeDisplayName(customShapes[i % customShapes.length])
                : raw[i].name,
        icon: raw[i].icon,
        columns: _progressiveColumns(i + 1),
        rows: (i + 1) >= 200 ? _fullScreenRows(i + 1) : null,
        difficulty: _progressiveDifficulty(i + 1),
        customShape: ((i + 1) <= 4 || (i + 1) >= 200)
            ? CustomMaskShape.none
            : customShapes[i % customShapes.length],
      ),
  ];
}

String _progressiveDifficulty(int levelNum) {
  if (levelNum <= 15) return 'Easy';
  if (levelNum <= 49) return 'Medium';
  if (levelNum <= 120) return 'Hard';
  if (levelNum < 200) return 'Expert';
  return 'Master';
}

String _shapeDisplayName(CustomMaskShape shape) {
  switch (shape) {
    case CustomMaskShape.none:
      return 'Classic';
    case CustomMaskShape.crown:
      return 'Crown';
    case CustomMaskShape.butterfly:
      return 'Butterfly';
    case CustomMaskShape.fish:
      return 'Fish';
    case CustomMaskShape.apple:
      return 'Apple';
    case CustomMaskShape.tree:
      return 'Pine Tree';
    case CustomMaskShape.robot:
      return 'Robot';
    case CustomMaskShape.elephant:
      return 'Elephant';
    case CustomMaskShape.bird:
      return 'Bird';
    case CustomMaskShape.atSign:
      return '@ Sign';
    case CustomMaskShape.abcLetters:
      return 'ABC';
    case CustomMaskShape.whale:
      return 'Whale';
    case CustomMaskShape.cactus:
      return 'Cactus';
    case CustomMaskShape.guitar:
      return 'Guitar';
    case CustomMaskShape.catFace:
      return 'Cat';
    case CustomMaskShape.bearFace:
      return 'Bear';
    case CustomMaskShape.bunnyFace:
      return 'Bunny';
    case CustomMaskShape.owl:
      return 'Owl';
    case CustomMaskShape.penguin:
      return 'Penguin';
    case CustomMaskShape.octopus:
      return 'Octopus';
    case CustomMaskShape.ghost:
      return 'Ghost';
    case CustomMaskShape.alien:
      return 'Alien';
    case CustomMaskShape.duck:
      return 'Duck';
    case CustomMaskShape.fox:
      return 'Fox';
    case CustomMaskShape.dino:
      return 'Dino';
    case CustomMaskShape.castle:
      return 'Castle';
    case CustomMaskShape.sailboat:
      return 'Sailboat';
    case CustomMaskShape.mushroom:
      return 'Mushroom';
    case CustomMaskShape.rocket:
      return 'Rocket';
    case CustomMaskShape.heart:
      return 'Heart';
    case CustomMaskShape.star:
      return 'Star';
    case CustomMaskShape.umbrella:
      return 'Umbrella';
  }
}

int _progressiveColumns(int levelNum) {
  if (levelNum == 1) return 3;
  if (levelNum == 2) return 4;
  if (levelNum == 3) return 5;
  if (levelNum == 4) return 6;
  if (levelNum <= 10) return 7 + (levelNum - 5); // 7..12
  if (levelNum <= 25) return 14 + ((levelNum - 11) ~/ 4); // 14..17
  if (levelNum <= 49) return 18 + ((levelNum - 26) ~/ 4); // 18..23
  if (levelNum <= 120) return 26;
  if (levelNum < 200) return 30;
  // Levels 200..250: full-screen portrait grids (22..26 columns x 34..40 rows).
  return 22 + ((levelNum - 200) ~/ 12);
}

int _fullScreenRows(int levelNum) {
  final cols = _progressiveColumns(levelNum);
  return (cols * 1.55).round();
}
