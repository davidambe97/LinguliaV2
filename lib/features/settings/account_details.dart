import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountDetailsScreen extends StatefulWidget {
  static const String id = 'AccountDetailsScreen';

  @override
  _AccountDetailsScreenState createState() => _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends State<AccountDetailsScreen> {
  final User? user = FirebaseAuth.instance.currentUser;

  Future<void> _showEditNameDialog() async {
    final TextEditingController _nameController = TextEditingController(text: user?.displayName ?? '');
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Edit Display Name'),
              content: TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Display Name',
                  hintText: 'Enter your name',
                ),
              ),
              actions: [
                TextButton(
                  child: Text('Cancel'),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
                isSaving
                    ? CircularProgressIndicator()
                    : TextButton(
                  child: Text('Save'),
                  onPressed: () async {
                    if (_nameController.text.isNotEmpty) {
                      setState(() {
                        isSaving = true;
                      });

                      try {
                        await user!.updateDisplayName(_nameController.text);
                        await user!.reload();
                        FirebaseAuth.instance.currentUser; // Refresh current user data
                        Navigator.of(context).pop(); // Close the dialog
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Display name updated successfully')),
                        );
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to update display name')),
                        );
                      } finally {
                        setState(() {
                          isSaving = false;
                        });
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Account details'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            children: [
              if (user?.photoURL != null)
                CircleAvatar(
                  radius: 50,
                  backgroundImage: NetworkImage(user!.photoURL!),
                ),
              SizedBox(height: 20),
              ListTile(
                leading: Icon(Icons.person),
                title: Text('Name'),
                subtitle: Text(user?.displayName ?? 'N/A'),
                trailing: IconButton(
                  icon: Icon(Icons.edit),
                  onPressed: _showEditNameDialog,
                ),
              ),
              ListTile(
                leading: Icon(Icons.email),
                title: Text('Email'),
                subtitle: Text(user?.email ?? 'N/A'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
