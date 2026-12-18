final class AppRouteNames {
  static const String blocRoute = "/blocRoute";

  // Auth
  static const String login = "/login";

  // Home
  static const String home = "/";

  // home -> Farmer
  // home -> Farmer -> Create Farmer
  // home -> Farmer -> Search Farmer
  static const String farmers = "farmers";
  static const String createFarmers = "createFarmer";
  static const String editFarmer = "editFarmer";
  static const String searchFarmers = "searchFarmer";
  static const String farmerPlantations = "farmerPlantations";

  // Home -> Plantation view -> Edit
  static const String editPage = "editPage";
  // Home -> Plantation view -> Remote edit (без GPS, только
  // административные поля — см. docs/superpowers/specs/2026-08-13-remote-edit-design.md)
  static const String editRemotePage = "editRemotePage";

  // Home -> Farmer -> Map -> Create Plannation -> View Plantation
  static const String detailPage = "detailPage";
  static const String natificationPage = "natificationPage";
  static const String recheckPage = "recheckPage";
  static const String approvedPage = "approvedPage";
  static const String pendingPage = "pendingPage";
  static const String plantationView = "plantationView";
  static const String plantationMapView = "plantationMapView";
  static const String nearbyPlantations = "nearbyPlantations";
  static const String subAreaDraw = "subAreaDraw";
  static const String contourEdit = "contourEdit";
  static const String farmersStatistics = "farmersStatistics";
  static const String devices = "devices";
  static const String uploadQueue = "uploadQueue";

  // Home -> Tasks (список — вкладка на home, карточка — отдельный экран)
  static const String taskDetail = "taskDetail";
}
