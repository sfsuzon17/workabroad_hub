// Korean translations for features added in version 4 (messages page,
// AI translation, message delete and ticks, Contact us chat, Admin panel,
// About page contact details). Looked up after [koStrings] and [koStrings2].

const Map<String, String> koStrings3 = {
  // Messages page
  'A conversation starts for every job application.': '지원할 때마다 대화가 시작됩니다.',
  'Chat about your applications. Messages can be translated with AI.': '지원에 관해 대화하세요. 메시지는 AI로 번역할 수 있습니다.',
  'Choose a conversation': '대화를 선택하세요',
  'No conversations match': '일치하는 대화가 없습니다',
  'No conversations yet': '아직 대화가 없습니다',
  'Search conversations': '대화 검색',
  'Unread ({n})': '읽지 않음 ({n})',
  'You': '나',

  // Chat: delete, ticks, copy
  'Copy': '복사',
  'Copied.': '복사되었습니다.',
  'Delete for everyone': '모두에게서 삭제',
  'Delete for everyone?': '모두에게서 삭제할까요?',
  'Delete for me': '나에게서 삭제',
  'Delete for me?': '나에게서 삭제할까요?',
  'Delete this message?': '이 메시지를 삭제할까요?',
  'This cannot be undone.': '되돌릴 수 없습니다.',
  'The message will be hidden only for you. The other person can still see it.': '메시지가 나에게만 숨겨집니다. 상대방은 계속 볼 수 있습니다.',
  'The message will be replaced with "This message was deleted" for both of you.': '두 사람 모두에게 메시지가 "삭제된 메시지입니다"로 바뀝니다.',
  'This message was deleted': '삭제된 메시지입니다',
  'Message options': '메시지 옵션',
  'Sent': '보냄',
  'Delivered': '전달됨',
  'Seen': '읽음',

  // AI translation
  'AI translation': 'AI 번역',
  'AI translation is not turned on for this website yet.': '이 웹사이트에서는 아직 AI 번역이 켜져 있지 않습니다.',
  'Too many translations right now. Please wait a minute and try again.': '지금 번역 요청이 너무 많습니다. 1분 후 다시 시도해 주세요.',
  'Translation is not available right now. Please try again.': '지금은 번역을 사용할 수 없습니다. 다시 시도해 주세요.',
  'Translate': '번역',
  'Translate incoming messages automatically': '받은 메시지 자동 번역',
  'Translate messages into': '메시지 번역 언어',
  'Translate my message': '내 메시지 번역',
  'Translate my message into': '내 메시지를 번역할 언어',
  'Translated. Check the text, then press Send.': '번역되었습니다. 내용을 확인한 후 보내기를 누르세요.',
  'Translating…': '번역 중…',
  'Translation language': '번역 언어',

  // Contact us chat
  'Ask about jobs, your account, visas or anything else. The WorkAbroad Hub team will reply here.':
      '일자리, 계정, 비자 등 무엇이든 물어보세요. WorkAbroad Hub 팀이 여기에서 답변합니다.',
  'Chat with us': '채팅으로 문의',
  'Contact us': '문의하기',
  'How can we help?': '무엇을 도와드릴까요?',
  'Leave us a message, or log in to chat with us live.': '메시지를 남기거나 로그인하여 실시간으로 채팅하세요.',
  'Message sent!': '메시지를 보냈습니다!',
  'Send message': '메시지 보내기',
  'Thank you. We will reply to {email} soon. Log in to chat with us directly next time.':
      '감사합니다. 곧 {email}(으)로 답변드리겠습니다. 다음에는 로그인하여 바로 채팅하세요.',
  'We usually reply within one day.': '보통 하루 안에 답변드립니다.',
  'We will reply to your email.': '이메일로 답변드립니다.',
  'WorkAbroad Hub support': 'WorkAbroad Hub 고객지원',
  'You are replying as the site team.': '사이트 팀으로 답변하고 있습니다.',
  'Your name': '이름',
  'Reply from WorkAbroad Hub': 'WorkAbroad Hub의 답변',

  // Admin panel
  'Admin panel': '관리자 패널',
  'Only visible to the site owner.': '사이트 소유자만 볼 수 있습니다.',
  'The Admin panel is only for the site owner.': '관리자 패널은 사이트 소유자만 사용할 수 있습니다.',
  'Overview': '개요',
  'Support chats': '문의 채팅',
  'Contact form': '문의 양식',
  'Contact info': '연락처 정보',
  'New contact messages': '새 문의 메시지',
  'No contact messages yet': '아직 문의 메시지가 없습니다',
  'No support chats yet': '아직 문의 채팅이 없습니다',
  'Messages from visitors who are not logged in appear here.': '로그인하지 않은 방문자의 메시지가 여기에 표시됩니다.',
  'When signed-in users press "Contact us", their chats appear here.': '로그인한 사용자가 "문의하기"를 누르면 채팅이 여기에 표시됩니다.',
  'Mark as handled': '처리 완료로 표시',
  'Mark as new': '새 메시지로 표시',
  'Reply by email': '이메일로 답장',
  'Reports': '신고',
  'User': '사용자',
  'Contact details on the About page': '소개 페이지의 연락처',
  'Contact details saved. They now appear on the About page.': '연락처가 저장되었습니다. 이제 소개 페이지에 표시됩니다.',
  'Leave a field empty to hide it.': '항목을 비워 두면 표시되지 않습니다.',
  'Name or organisation': '이름 또는 기관명',
  'Office hours (optional)': '운영 시간 (선택)',

  // About page
  'Name': '이름',
  'Office hours': '운영 시간',
  'Questions, feedback or problems with a job? Get in touch.': '질문, 의견 또는 일자리 관련 문제가 있으신가요? 연락 주세요.',

  // Job contact phone
  'Company contact number': '회사 연락처',
  'e.g. 051-123-4567': '예: 051-123-4567',

  // Remove photo / logo
  'Remove photo': '사진 삭제',
  'Remove profile photo?': '프로필 사진을 삭제할까요?',
  'Profile photo removed.': '프로필 사진이 삭제되었습니다.',
  'Your initials will be shown instead.': '대신 이름 이니셜이 표시됩니다.',
  'Remove logo': '로고 삭제',
  'Logo removed. Press Save to apply it.': '로고가 삭제되었습니다. 저장을 눌러 적용하세요.',

  // City or district picker
  'Choose a city or district': '도시 또는 구 선택',
  'Search, e.g. Haeundae or 해운대': '검색 (예: 해운대, Haeundae)',
  'Anywhere in Korea': '전국',
  'All of {region}': '{region} 전체',
  'No places match your search.': '검색과 일치하는 지역이 없습니다.',
};
