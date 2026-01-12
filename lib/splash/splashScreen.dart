import 'dart:async';
import 'package:flutter/material.dart';
import '../home/homeScreen.dart';


class Splashscreen extends StatefulWidget {
  const Splashscreen({super.key});

  @override
  State<Splashscreen> createState() => _SplashscreenState();
}

class _SplashscreenState extends State<Splashscreen> {
  @override
  void initState() {
    Timer(Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => Homescreen()),
      );
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            AnimatedScale(
              scale: -1,
              duration: Duration(seconds: 2),
              child: CircleAvatar(
                radius: 40,
                backgroundImage: AssetImage("assets/editing_logo.jpg"),
              ),
            ),
            SizedBox(height: 20),
            Text(
              "Video Editing",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}