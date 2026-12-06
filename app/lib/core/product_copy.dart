class RecallBenefit {
  final String title;
  final String description;
  const RecallBenefit(this.title, this.description);
}

class ProductCopy {
  static const headline = 'Remember the decision.\nFind the reason.';
  static const description = 'Find decisions, reasons and lessons in the records your team saves.';
  static const version = '1.11.0';
  static const benefits = [
    RecallBenefit('Decision context', 'Find the reasons recorded behind a decision.'),
    RecallBenefit('Source references', 'Open the original record to check the context behind a result.'),
    RecallBenefit('Project timeline', 'Revisit saved decisions, meetings and updates in date order.'),
    RecallBenefit('Related knowledge', 'When you add a record, discover matching past records worth reviewing.'),
    RecallBenefit('Team handovers', 'Help the next teammate pick up context from saved project history.'),
    RecallBenefit('Project collections', 'Keep each project’s notes and documents together.'),
  ];
  static const questions = [
    'Why did we choose this design?',
    'What problems did we record last time?',
    'What changed after the review?',
  ];
  static const closing = 'People move on. Knowledge should stay.';
}
