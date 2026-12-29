/// The shop, as one library: the API, the state every screen shares, the pieces they are built
/// from and the screens themselves. A screen outside `features/shop` imports this file only.
library;

export 'data/shop_api.dart';
export 'data/shop_errors.dart';
export 'models/shop_models.dart';
export 'pages/shop_account_pages.dart';
export 'pages/shop_addresses_page.dart';
export 'pages/shop_cart_page.dart';
export 'pages/shop_checkout_page.dart';
export 'pages/shop_departments_page.dart';
export 'pages/shop_home_page.dart';
export 'pages/shop_list_page.dart';
export 'pages/shop_nav.dart';
export 'pages/shop_order_pages.dart';
export 'pages/shop_payment.dart';
export 'pages/shop_prescription_page.dart';
export 'pages/shop_product_page.dart';
export 'pages/shop_search_page.dart';
export 'shop_words.dart';
export 'state/shop_state.dart';
export 'widgets/shop_format.dart';
export 'widgets/shop_ui.dart';
