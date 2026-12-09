import '../../shared/widgets/foundation/ui_v1_widgets.dart';

Map<String, List<String>> get referenceStates => {
      'emptyCart': [
        'bag',
        ui('A little room for you.', '给你的灵感，留一点位置。'),
        ui('Your bag is empty. Find a canvas and add your own touch.',
            '购物车还是空的。选一件好物，加入你的心意。'),
        'shop',
        ui('Find your canvas', '去发现好物')
      ],
      'emptyOrders': [
        'box',
        ui('Your first good thing awaits.', '第一件小美好，在等你。'),
        ui('Your saved orders will appear here. Ready to make something yours?',
            '保存的订单会展示在这里。准备开始一次创作吗？'),
        'shop',
        ui('Explore the shop', '逛逛商城')
      ],
      'noProducts': [
        'shop',
        ui('Nothing here just yet.', '暂时没有符合条件的商品。'),
        ui('Try another category or clear your current filters.',
            '试试其他分类，或清除当前筛选。'),
        'shop',
        ui('Clear filters', '清除筛选')
      ],
      'unavailable': [
        'bag',
        ui('Taking a little pause.', '这件好物，暂时休息一下。'),
        ui('This product or its approved source is no longer available. Your other designs are safe.',
            '该商品或已批准的来源暂不可用，其他设计不受影响。'),
        'shop',
        ui('Explore other products', '查看其他商品')
      ],
      'networkError': [
        'globe',
        ui('A little interruption.', '连接暂时中断。'),
        ui('We couldn’t load the latest information. Check your connection, then try again.',
            '暂时无法获取最新信息。请检查网络后重试。'),
        'home',
        ui('Try again', '重新加载')
      ],
      'quoteExpired': [
        'box',
        ui('A fresh look at delivery.', '重新确认配送报价。'),
        ui('Your bag or destination changed. Choose a current delivery quote before saving the order.',
            '购物车或目的地已变化。保存订单前，请重新选择有效报价。'),
        'checkoutDelivery',
        ui('Review delivery options', '重新查看配送')
      ],
      'checkoutPending': [
        'box',
        ui('Let’s make sure.', '正在确认订单结果。'),
        ui('The response didn’t arrive. Keep the same submission intent while checking; don’t create a second order.',
            '提交响应未到达。请保留原提交意图继续确认，不要重复创建新订单。'),
        'orderDetail',
        ui('Check order status', '查看订单状态')
      ],
      'saveConflict': [
        'bag',
        ui('A newer idea is here.', '检测到更新的设计版本。'),
        ui('This draft was updated elsewhere. Review the latest version before saving your changes.',
            '该草稿已在其他地方更新。保存前，请先查看最新版本。'),
        'designDetail',
        ui('Review latest design', '查看最新设计')
      ],
      'previewError': [
        'bag',
        ui('One more look.', '预览暂时未完成。'),
        ui('Your edits are still here. Retry the preview before adding this design to your bag.',
            '你的修改仍保留着。请重试预览，完成后再加入购物车。'),
        'detail',
        ui('Retry preview', '重试预览')
      ],
      'notFound': [
        'help',
        ui('A little off the path.', '好像走错了一小步。'),
        ui('This link may have changed, or the page is no longer available.',
            '链接可能已变化，或页面已不可用。'),
        'shop',
        ui('Back to the shop', '返回商城')
      ],
    };
