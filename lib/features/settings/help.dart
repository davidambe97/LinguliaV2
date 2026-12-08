import 'package:flutter/material.dart';

class HelpSection extends StatelessWidget {
  static const String id = 'HelpSection';
  final List<FaqItem> faqItems = [
    FaqItem(
      question: 'How do I reset my password?',
      answer:
          'To reset your password, go to the Recovery page and tap on "Request Password Change". A reset link will be sent to your registered email.',
    ),
    FaqItem(
      question: 'How can I contact support?',
      answer:
          'You can contact support by sending an email to trainingSimplified@gmail.com or by visiting the Contact Us page.',
    ),
    FaqItem(
      question: 'How do I log out?',
      answer:
          'To log out, go to the Settings page and tap on the "Log Out" option.',
    ),
    FaqItem(
      question: 'How do I delete my account?',
      answer:
          'To delete your account, please contact support at support@example.com with your account details.',
    ),
    FaqItem(
      question: 'How do I use this language learning app?',
      answer:
          '''This app helps you reinforce new phrases by allowing you to add them to your personalized list "My List". Once added, the system will send these phrases to you at random intervals throughout the day, promoting spaced repetition for better retention.
          The repetition process works by sending your focus phrase to you initially. After a few repetitions, new random phrases from your list will be introduced to keep things varied and engaging. The system starts by sending notifications at 10-minute intervals and gradually increases the time between notifications to 20 minutes, 30 minutes, and eventually to hourly notifications, depending on the number of repetitions.
          The idea is to expose you to the same phrase multiple times while also mixing in new phrases, so you gradually learn more phrases over time without feeling overwhelmed. The goal is to integrate learning into your daily routine, making it easier for you to remember and use new phrases in real-life conversations.
          You can add phrases to your list via the enter phrase widget or the add phrase page.''',
    ),
    FaqItem(
      question: 'Can I make a suggestion?',
      answer:
          'Naturally, we would like to make this app as customized and personalized to you to help you learn / remember as much as possible. Any suggestion is welcomed, will be taken into consideration and implemented in the next update if it was possible to do so. Please email trainingsimplified@gmail.com with the subject "Suggestion" or feel free to contact support :)',
    ),
    FaqItem(
      question: 'Upcoming Changes?',
      answer:
          '1.Ability to section out phrases into different categorise. i.e Food Words, Transport Words, etc. This will also affect downloaded language packs, making it easier for users to find words much quicker. 2.The ability to search the system for any word rather than just scrolling through the list. 3.The ability to schedule more than one list to be sent back as notifications. 4.The ability to set notification schedule for certain phrases, helping you reinforce that particular word your struggling with. 5.Ability to change current, theme because why not. allowing you to really customize the app to your style',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Help'),
        backgroundColor: Color(0xFF48C6EF),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: faqItems.length,
        itemBuilder: (context, index) {
          return ExpansionTile(
            title: Text(
              faqItems[index].question,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  faqItems[index].answer,
                  style: TextStyle(fontSize: 14, color: Colors.black54),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class FaqItem {
  final String question;
  final String answer;

  FaqItem({required this.question, required this.answer});
}
