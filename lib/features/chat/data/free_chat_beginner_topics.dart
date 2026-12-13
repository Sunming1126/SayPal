part of 'free_chat_topics.dart';

const _beginnerTopics = <FreeChatTopicCategory, List<FreeChatTopic>>{
  FreeChatTopicCategory.food: [
    (title: '我喜欢的水果', question: 'Apples or bananas?', artwork: 'fruit'),
    (title: '喝点什么', question: 'Milk or water?', artwork: 'drinks'),
    (title: '我的早餐', question: 'Do you like eggs?', artwork: 'breakfast'),
  ],
  FreeChatTopicCategory.daily: [
    (
      title: '我现在的心情',
      question: 'Are you happy or tired today?',
      artwork: 'beginner-curated-2',
    ),
    (
      title: '我的玩具',
      question: 'What color is your toy?',
      artwork: 'beginner-daily-1',
    ),
    (
      title: '起床啦',
      question: 'What do you do first in the morning?',
      artwork: 'beginner-daily-2',
    ),
    (
      title: '收拾房间',
      question: 'Where is your teddy bear?',
      artwork: 'beginner-daily-3',
    ),
  ],
  FreeChatTopicCategory.family: [
    (
      title: '一起找东西',
      question: 'Is your book on the table or under it?',
      artwork: 'beginner-curated-3',
    ),
    (
      title: '和家人做饭',
      question: 'Do you help make dinner?',
      artwork: 'beginner-family-1',
    ),
    (
      title: '给家人帮忙',
      question: 'Can you set the table?',
      artwork: 'beginner-family-2',
    ),
    (
      title: '睡前故事',
      question: 'Which story do you like?',
      artwork: 'beginner-family-3',
    ),
    (
      title: '视频打招呼',
      question: 'Can you wave in a video call?',
      artwork: 'beginner-technology-2',
    ),
  ],
  FreeChatTopicCategory.school: [
    (
      title: '我的书包',
      question: 'What is in your bag?',
      artwork: 'beginner-school-1',
    ),
    (
      title: '一起画画',
      question: 'Can you draw a cat?',
      artwork: 'beginner-school-2',
    ),
    (title: '最喜欢的课', question: 'Art or music?', artwork: 'beginner-school-3'),
  ],
  FreeChatTopicCategory.nature: [
    (
      title: '我喜欢的动物',
      question: 'Do you like pandas?',
      artwork: 'beginner-nature-1',
    ),
    (
      title: '农场里的声音',
      question: 'What sound does a cow make?',
      artwork: 'beginner-nature-2',
    ),
    (
      title: '小动物会做什么',
      question: 'Can a duck swim?',
      artwork: 'beginner-nature-3',
    ),
  ],
  FreeChatTopicCategory.weather: [
    (
      title: '今天的天气',
      question: 'Is it sunny or rainy?',
      artwork: 'beginner-weather-1',
    ),
    (
      title: '冷天穿什么',
      question: 'What do you wear when it’s cold?',
      artwork: 'beginner-weather-2',
    ),
    (
      title: '雨伞是什么颜色',
      question: 'What color is your umbrella?',
      artwork: 'beginner-weather-3',
    ),
  ],
  FreeChatTopicCategory.travel: [
    (title: '周末去哪儿', question: 'Park or zoo?', artwork: 'beginner-travel-1'),
    (title: '怎么去公园', question: 'Bus or bike?', artwork: 'beginner-travel-2'),
    (
      title: '野餐带什么',
      question: 'What snack would you bring?',
      artwork: 'picnic',
    ),
  ],
  FreeChatTopicCategory.sports: [
    (
      title: '我会的运动',
      question: 'Can you ride a bike?',
      artwork: 'beginner-sports-1',
    ),
    (
      title: '周末动一动',
      question: 'Do you like swimming?',
      artwork: 'beginner-sports-2',
    ),
    (
      title: '一起玩游戏',
      question: 'What game do you like?',
      artwork: 'beginner-sports-3',
    ),
    (
      title: '家里的小机器人',
      question: 'What can a toy robot do?',
      artwork: 'beginner-technology-1',
    ),
    (
      title: '听一首歌',
      question: 'Can you clap to this song?',
      artwork: 'beginner-technology-3',
    ),
  ],
  FreeChatTopicCategory.communication: [
    (
      title: '第一次打招呼',
      question: 'What do you say to a new friend?',
      artwork: 'beginner-curated-1',
    ),
    (
      title: '借一支铅笔',
      question: 'How do you ask for a pencil?',
      artwork: 'beginner-communication-1',
    ),
    (
      title: '别人帮忙后',
      question: 'What do you say when someone helps?',
      artwork: 'beginner-communication-2',
    ),
    (
      title: '过生日',
      question: 'What do you say on a birthday?',
      artwork: 'beginner-communication-3',
    ),
  ],
  FreeChatTopicCategory.observations: [
    (
      title: '数数积木',
      question: 'How many blocks do you have?',
      artwork: 'beginner-observations-1',
    ),
    (
      title: '选一个气球',
      question: 'Red or blue?',
      artwork: 'beginner-observations-2',
    ),
    (
      title: '找不同',
      question: 'Which one is bigger?',
      artwork: 'beginner-observations-3',
    ),
  ],
  FreeChatTopicCategory.community: [
    (
      title: '在文具店买东西',
      question: 'A pencil or an eraser?',
      artwork: 'beginner-curated-4',
    ),
    (
      title: '家里的节日',
      question: 'What do you eat at a festival?',
      artwork: 'beginner-culture-1',
    ),
    (
      title: '图书馆',
      question: 'What book do you want to borrow?',
      artwork: 'beginner-culture-2',
    ),
    (
      title: '爱护公园',
      question: 'Where does the rubbish go?',
      artwork: 'beginner-culture-3',
    ),
  ],
};
