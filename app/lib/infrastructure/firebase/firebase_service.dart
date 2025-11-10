import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

class FirebaseService {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final FirebaseFunctions functions;

  FirebaseService({
    FirebaseAuth? authInstance,
    FirebaseFirestore? firestoreInstance,
    FirebaseFunctions? functionsInstance,
  })  : auth = authInstance ?? FirebaseAuth.instance,
        firestore = firestoreInstance ?? FirebaseFirestore.instance,
        functions = functionsInstance ?? FirebaseFunctions.instance;
}


