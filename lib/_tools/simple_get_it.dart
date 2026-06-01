// 簡單版 GetIt，用來理解原理

void main() {
  final locator = SimpleGetIt.I;

  // 注冊
  locator.registerSingleton<AuthService>(AuthService());
  locator.registerLazySingleton<ApiService>(() => ApiService());

  // 取用
  final auth = locator.get<AuthService>();
  final api = locator.get<ApiService>();

  auth.login();
  api.fetchData();

  // 驗證是同一個物件
  final auth2 = locator.get<AuthService>();
  print('同一個 AuthService？${identical(auth, auth2)}'); // true

  // 嘗試取用未注冊的物件
  try {
    locator.get<String>();
  } catch (e) {
    print('錯誤：$e');
  }
}

// ─────────────────────────────────────────
// 簡單版 GetIt
// ─────────────────────────────────────────

class SimpleGetIt {
  // static 變數：整個程式只有一份，所有地方存取的都是同一個
  static final SimpleGetIt I = SimpleGetIt._();

  // 私有建構子：外部無法 new SimpleGetIt()，只能透過 I 存取
  SimpleGetIt._();

  // 已建立的物件
  final Map<Type, Object> _instances = {};

  // 工廠函式（lazy 用）
  final Map<Type, Object Function()> _factories = {};

  // 直接注冊一個已建立的物件
  void registerSingleton<T extends Object>(T instance) {
    _instances[T] = instance;
  }

  // 注冊工廠函式，第一次 get 時才建立物件
  void registerLazySingleton<T extends Object>(T Function() factory) {
    _factories[T] = factory;
  }

  // 取出物件
  T get<T extends Object>() {
    // 已有實例，直接回傳
    if (_instances.containsKey(T)) {
      return _instances[T] as T;
    }

    // 有工廠函式，建立後存起來再回傳
    if (_factories.containsKey(T)) {
      final instance = _factories[T]!() as T;
      _instances[T] = instance; // 存起來，下次不用再建立
      return instance;
    }

    throw Exception('$T 尚未注冊，請先呼叫 registerSingleton 或 registerLazySingleton');
  }

  // 清除所有注冊（測試時很有用）
  void reset() {
    _instances.clear();
    _factories.clear();
  }
}

// ─────────────────────────────────────────
// 測試用的假服務
// ─────────────────────────────────────────

class AuthService {
  void login() => print('AuthService: 登入成功');
}

class ApiService {
  ApiService() {
    print('ApiService: 建立了（Lazy，第一次 get 才執行）');
  }
  void fetchData() => print('ApiService: 取得資料');
}
