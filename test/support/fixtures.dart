import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';

const testCategories = [
  CategorySummary(
    id: 'cat_apparel',
    name: 'Apparel',
    slug: 'apparel',
    parentId: null,
    productCount: 2,
    imageUrl: null,
  ),
  CategorySummary(
    id: 'cat_mugs',
    name: 'Mugs',
    slug: 'mugs',
    parentId: null,
    productCount: 2,
    imageUrl: null,
  ),
  CategorySummary(
    id: 'cat_t-shirts',
    name: 'T-Shirts',
    slug: 't-shirts',
    parentId: 'cat_apparel',
    productCount: 1,
    imageUrl: null,
  ),
];

const testProducts = [
  ProductSummary(
    id: 'prd_tote',
    slug: 'everyday-canvas-tote',
    title: 'Everyday Canvas Tote',
    imageUrl: null,
    mode: ProductMode.readyToBuy,
    variants: [
      ProductVariantSummary(
        id: 'var_tote',
        title: 'Default',
        priceCents: 1800,
      ),
    ],
  ),
  ProductSummary(
    id: 'prd_mug',
    slug: 'a-little-moment-mug',
    title: 'A Little Moment Mug',
    imageUrl: null,
    mode: ProductMode.easyCustomize,
    variants: [
      ProductVariantSummary(
        id: 'var_mug_a',
        title: 'Small',
        priceCents: 1200,
      ),
      ProductVariantSummary(
        id: 'var_mug_b',
        title: 'Large',
        priceCents: 1600,
      ),
    ],
  ),
];

const oneTestProduct = [
  ProductSummary(
    id: 'prd_tote',
    slug: 'everyday-canvas-tote',
    title: 'Everyday Canvas Tote',
    imageUrl: null,
    mode: ProductMode.readyToBuy,
    variants: [
      ProductVariantSummary(
        id: 'var_tote',
        title: 'Default',
        priceCents: 1800,
      ),
    ],
  ),
];
