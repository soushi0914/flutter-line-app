import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const WorkBoardApp());
}

/* =========================
   APP ROOT
========================= */

class WorkBoardApp extends StatelessWidget {
  const WorkBoardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clinic Task Board',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
      ),
      home: const AuthGate(),
    );
  }
}

/* =========================
   AUTH GATE
========================= */

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const LoginPage();
        }
        return const TeamListPage();
      },
    );
  }
}

/* =========================
   COLORS
========================= */

class AppColors {
  static const primary = Color(0xFF2F80ED);
  static const primaryDark = Color(0xFF1C5FB8);
}

/* =========================
   LOGIN PAGE
========================= */

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passController = TextEditingController();

  bool loading = false;

  Future<void> login() async {
    try {
      setState(() => loading = true);

      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passController.text.trim(),
      );
    } on FirebaseAuthException catch (e) {
      showError(e.message ?? e.code);
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> register() async {
    final password = passController.text.trim();

    // 🔥 ここが重要（弱パスワード対策）
    if (password.length < 6) {
      showError('パスワードは6文字以上にしてください');
      return;
    }

    try {
      setState(() => loading = true);

      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      showError(e.message ?? e.code);
    } finally {
      setState(() => loading = false);
    }
  }

  void showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Clinic Task Board', style: TextStyle(fontSize: 24)),
            TextField(
              controller: emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: passController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 20),

            if (loading) const CircularProgressIndicator(),

            if (!loading) ...[
              ElevatedButton(onPressed: login, child: const Text('Login')),
              TextButton(onPressed: register, child: const Text('Register')),
            ],
          ],
        ),
      ),
    );
  }
}

/* =========================
   TEAM LIST
========================= */

class TeamListPage extends StatelessWidget {
  const TeamListPage({super.key});

  Future<void> createTeam() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final doc = FirebaseFirestore.instance.collection('teams').doc();

    await doc.set({
      'name': 'New Team',
      'memberIds': [uid],
      'createdAt': FieldValue.serverTimestamp(),
    });

    await doc.collection('members').doc(uid).set({
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teams'),
        actions: [
          IconButton(onPressed: createTeam, icon: const Icon(Icons.add)),
        ],
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('teams')
            .where('memberIds', arrayContains: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          return ListView(
            children: docs.map((doc) {
              return ListTile(
                title: Text(doc['name']),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TaskPage(teamId: doc.id)),
                  );
                },
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

/* =========================
   TASK PAGE
========================= */

class TaskPage extends StatelessWidget {
  final String teamId;

  const TaskPage({super.key, required this.teamId});

  Future<void> addTask() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    await FirebaseFirestore.instance
        .collection('teams')
        .doc(teamId)
        .collection('tasks')
        .add({
          'title': 'New Task',
          'description': '',
          'status': 'todo',
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [IconButton(onPressed: addTask, icon: const Icon(Icons.add))],
      ),
      body: StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection('teams')
            .doc(teamId)
            .collection('tasks')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final tasks = snapshot.data!.docs;

          return ListView(
            children: tasks.map((t) {
              return ListTile(
                title: Text(t['title']),
                subtitle: Text(t['status']),
                trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () async {
                    await t.reference.delete();
                  },
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
