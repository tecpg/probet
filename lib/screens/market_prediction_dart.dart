import 'package:flutter/material.dart';

class PredictionData {
  static Map<String, String> predictions = {
    "HOME WIN": "1X",
    "HOME DC": "1X",
    "AWAY WIN": "X2",
    "AWAY DC": "X2",
  };

  // Method to get the value based on a key
  static String getPredictionValue(String key) {
    return predictions[key] ??
        key; // Return mapped value or original key if not found
  }
}
