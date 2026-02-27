import 'package:flutter/material.dart';
// HTTP ve Convert kütüphanelerini şimdilik kullanmadığımız için uyarı vermesin diye kaldırdık.

void main() {
  runApp(const TasarimPassApp());
}

class TasarimPassApp extends StatelessWidget {
  const TasarimPassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TasarımPass',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: Colors.deepPurpleAccent,
          secondary: Colors.deepPurpleAccent,
          surface: Color(0xFF1E1E1E),
        ),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

// ==========================================
// 1. GİRİŞ VE KAYIT EKRANI
// ==========================================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  bool isLogin = true;

  Future<void> handleAuth() async {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => MainDashboard(
          username: _userController.text.isEmpty
              ? "Hüseyin"
              : _userController.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: Opacity(
              opacity: 0.05,
              child: Image.asset(
                'assets/logo.png',
                width: 300,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.security,
                  size: 200,
                  color: Colors.white24,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(30.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.shield,
                  size: 80,
                  color: Colors.deepPurpleAccent,
                ),
                const SizedBox(height: 10),
                const Text(
                  "TasarımPass",
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 40),
                TextField(
                  controller: _userController,
                  decoration: InputDecoration(
                    labelText: "Kullanıcı Adı",
                    filled: true,
                    fillColor: const Color(0xFF1E1E1E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        style: BorderStyle.none,
                        width: 0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: _passController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: "Şifre",
                    filled: true,
                    fillColor: const Color(0xFF1E1E1E),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        style: BorderStyle.none,
                        width: 0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                ElevatedButton(
                  onPressed: handleAuth,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 55),
                    backgroundColor: Colors.deepPurpleAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isLogin ? "Giriş Yap" : "Kayıt Ol",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => isLogin = !isLogin),
                  child: Text(
                    isLogin ? "Hesabın yok mu? Kayıt Ol" : "Zaten hesabım var",
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 2. ANA EKRAN
// ==========================================
class MainDashboard extends StatefulWidget {
  final String username;
  const MainDashboard({super.key, required this.username});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  String activeCategory = "Tümü";
  final List<String> categories = [
    "Tümü",
    "Kişisel",
    "İş",
    "Sosyal Medya",
    "Oyunlar",
  ];

  void _askMasterPassword() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text(
            "Güvenlik Doğrulaması",
            style: TextStyle(color: Colors.white),
          ),
          content: const TextField(
            obscureText: true,
            decoration: InputDecoration(
              hintText: "Ana Parolanızı Girin",
              hintStyle: TextStyle(color: Colors.grey),
            ),
            style: TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("İptal", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Şifre 10 saniyeliğine görünür yapıldı."),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurpleAccent,
              ),
              child: const Text(
                "Onayla",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text(
            "Şifreyi Sil",
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            "Bu şifreyi silmek istediğinize emin misiniz? Silinen öğeler 7 gün boyunca Geri Dönüşüm Kutusu'nda saklanır.",
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("İptal", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Şifre çöp kutusuna taşındı.")),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
              child: const Text("Sil", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SettingsScreen()),
            );
          },
        ),
        title: const Text(
          "TasarımPass",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: categories.length,
              itemBuilder: (context, index) {
                final category = categories[index];
                final isActive = activeCategory == category;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      category,
                      style: TextStyle(
                        color: isActive ? Colors.white : Colors.white70,
                      ),
                    ),
                    selected: isActive,
                    selectedColor: Colors.deepPurpleAccent,
                    backgroundColor: const Color(0xFF1E1E1E),
                    // HATA DÜZELTİLDİ: borderSide yerine side kullanıldı
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide.none,
                    ),
                    onSelected: (selected) =>
                        setState(() => activeCategory = category),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildVaultCard(
                  "Netflix",
                  "huseyin@tasarimkurdu.com",
                  "netflix.com",
                ),
                _buildVaultCard("GitHub", "huseyin_dev", "github.com"),
                _buildVaultCard(
                  "Cloudflare",
                  "admin@tasarimkurdu.com",
                  "cloudflare.com",
                ),
                _buildVaultCard("Epic Games", "kurt_oyuncu", "epicgames.com"),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        backgroundColor: Colors.deepPurpleAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  Widget _buildVaultCard(String appName, String username, String domain) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      username,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    "https://logo.clearbit.com/$domain",
                    width: 40,
                    height: 40,
                    errorBuilder: (context, error, stackTrace) =>
                        const CircleAvatar(
                          backgroundColor: Colors.deepPurple,
                          child: Icon(Icons.security, color: Colors.white),
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "••••••••••••",
                  style: TextStyle(
                    fontSize: 24,
                    letterSpacing: 3,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.visibility_off,
                        color: Colors.white54,
                      ),
                      onPressed: _askMasterPassword,
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: _confirmDelete,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 3. AYARLAR EKRANI
// ==========================================
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Ayarlar",
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        children: [
          const Text(
            "huseyin@tasarimkurdu.com",
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 10),

          _buildSectionHeader(Icons.person_outline, "Hesap"),
          _buildSettingsGroup([
            _buildListTile("E-posta adresini değiştir"),
            _buildListTile("Şifreyi değiştir"),
            _buildListTile("Kurtarma Anahtarı"),
            _buildListTile("Çıkış yap"),
            _buildListTile("Hesabı sil"),
          ]),

          _buildSectionHeader(Icons.key, "Veri"),

          _buildSectionHeader(Icons.security, "Güvenlik"),
          _buildSettingsGroup([
            _buildSwitchTile("Biyometrik doğrulama", true),
            _buildListTile("Geçiş anahtarı"),
            _buildListTile("Aktif oturumları görüntüle"),
            _buildListTile("Uygulama kilidi"),
          ]),

          _buildSectionHeader(Icons.dark_mode_outlined, "Tema"),
          _buildSettingsGroup([
            _buildListTile("Aydınlık"),
            _buildListTile("Karanlık"),
            _buildListTile("Sistem", trailingIcon: Icons.check),
          ]),

          _buildSectionHeader(Icons.tune, "Genel"),
          _buildSettingsGroup([
            _buildListTile("Dil"),
            _buildListTile("Uygulama simgesi"),
            _buildSwitchTile("Büyük simgeler göster", true),
            _buildSwitchTile("Sıkıştırılmış mod", false),
            _buildSwitchTile("Kodları gizle", false),
            _buildSwitchTile(
              "Uygulama başladığında arama bölümüne odaklan",
              false,
            ),
            _buildSwitchTile("Kopyalarken uygulamayı küçült", true),
            _buildSwitchTile("Çökme ve hata bildirimi", false),
          ]),

          _buildSectionHeader(Icons.help_outline, "Destek"),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10, left: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF151515),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildListTile(
    String title, {
    IconData trailingIcon = Icons.chevron_right,
  }) {
    return ListTile(
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 15),
      ),
      trailing: Icon(trailingIcon, color: Colors.white54, size: 20),
      onTap: () {},
    );
  }

  Widget _buildSwitchTile(String title, bool initialValue) {
    return StatefulBuilder(
      builder: (context, setState) {
        return SwitchListTile(
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          value: initialValue,
          // HATA DÜZELTİLDİ: activeColor yerine activeTrackColor kullanıldı
          activeTrackColor: Colors.deepPurpleAccent,
          onChanged: (bool value) {
            setState(() => initialValue = value);
          },
        );
      },
    );
  }
}
