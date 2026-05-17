import 'package:flutter/foundation.dart';

/// Toggle between Mock/Demo data and live Supabase production.
/// Disabling Demo Mode to activate live Supabase authentication and database.
const bool kDemoMode = false;

/// Supabase Connection Configuration
const String kSupabaseUrl = 'https://ckqzyuxfbzmibksoehdc.supabase.co';
const String kSupabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNrcXp5dXhmYnptaWJrc29laGRjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY5NTM1MjgsImV4cCI6MjA5MjUyOTUyOH0.wwNKieDAr1AkGjNXcL8eIKSA7HBvjbVEgagcbtzlCA8';

/// Helper to check if credentials are valid
bool get kSupabaseConfigured => 
    kSupabaseUrl.startsWith('https://') && 
    kSupabaseAnonKey.length > 20;
