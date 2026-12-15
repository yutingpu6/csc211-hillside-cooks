import SwiftUI
import UniformTypeIdentifiers
import UIKit


private enum RecipeStyle {
    static let brown = Color(red: 113.0 / 255, green: 94.0 / 255, blue: 80.0 / 255)
    static let darkBrown = Color(red: 87.0 / 255, green: 62.0 / 255, blue: 44.0 / 255)
    static let cream = Color(red: 0.98, green: 0.97, blue: 0.95)
    static let gold = Color(red: 0.86, green: 0.66, blue: 0.35)
    static let green = Color(red: 135.0 / 255, green: 156.0 / 255, blue: 113.0 / 255)
    static let line = Color(red: 0.89, green: 0.87, blue: 0.83)
}

private struct Recipe: Identifiable {
    let id: String
    let title: String
    let image: String
    let rating: String
    let reviews: Int
    let time: String
    let difficulty: String
    let availability: String
    let ingredients: [String]
    var prepTime: String? = nil
    var cookTime: String? = nil
    var customSteps: String? = nil
    var customDetails: String? = nil
    var customKitchenware: [String] = []
    var customImageData: Data? = nil
}

private struct RecipeData: Decodable {
    let name: String
    let rating: Double
    let user_reviews: Int
    let prep_time: Int
    let cook_time: Int
    let details: String
    let kitchenware: [String]
    let ingredients: [String]
    let instructions: [String]
}

private enum RecipeDataStore {
    static let recipes: [Recipe] = {
        guard let url = Bundle.main.url(forResource: "recipe_data", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let source = try? JSONDecoder().decode([String: RecipeData].self, from: data) else { return [] }
        let orderedNames = ["Mixed Berry Pancakes", "Easy Buldak Ramen", "Strawberry Shortcake", "Homemade Chicken Alfredo Pasta", "Cheesy Pizza", "Air Fryer Onion Rings"]
        let metadata: [String: (id: String, image: String, difficulty: String)] = [
            "Mixed Berry Pancakes": ("pancakes", "Pancakes", "Beginner"),
            "Easy Buldak Ramen": ("ramen", "Ramen", "Beginner"),
            "Strawberry Shortcake": ("shortcake", "Shortcake", "Intermediate"),
            "Homemade Chicken Alfredo Pasta": ("alfredo", "Alfredo", "Advanced"),
            "Cheesy Pizza": ("pizza", "BookmarkPizza", "Intermediate"),
            "Air Fryer Onion Rings": ("onion-rings", "BookmarkOnionRings", "Beginner")
        ]
        return orderedNames.compactMap { key in
            guard let item = source[key], let meta = metadata[key] else { return nil }
            let minutes = item.prep_time + item.cook_time
            return Recipe(
                id: meta.id, title: item.name, image: meta.image,
                rating: String(format: "%.1f", item.rating), reviews: item.user_reviews,
                time: minutes >= 60 ? "\(minutes / 60) hr\(minutes % 60 == 0 ? "" : " \(minutes % 60) min")" : "\(minutes) min",
                difficulty: meta.difficulty, availability: FoodDataStore.availability(for: item.ingredients), ingredients: item.ingredients,
                prepTime: "\(item.prep_time) min", cookTime: "\(item.cook_time) min",
                customSteps: item.instructions.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n\n"),
                customDetails: item.details, customKitchenware: item.kitchenware
            )
        }
    }()
}

private struct FoodData: Decodable {
    let name: String
    let price: Double
    let stock: Int
    let quantity: Int
    let img: String
    let type: String
}

private enum FoodDataStore {
    private static let imageNames: [String: String] = [
        "strawberries.jpg": "ItemStrawberries", "spinach.jpg": "ItemSpinach", "alani.jpg": "ItemAlani",
        "lettuce.jpg": "ItemLettuce", "carrots.webp": "ItemBabyCarrots", "blackberries.jpg": "ItemBlackberries",
        "cooking_oil.jpg": "ItemCookingOil", "salt.webp": "ItemSalt", "pepper.png": "ItemPepper",
        "flour.avif": "ItemFlour", "sugar.avif": "ItemSugar", "sweet_tea.webp": "ItemSweetTea",
        "celsius.webp": "ItemCelsius", "milkis.webp": "ItemMilkis", "swed_meatballs.webp": "ItemSwedishMeatballs",
        "alfredo.avif": "ItemFettuccineAlfredo", "chicken_parm.jpg": "ItemChickenParmesan", "lasagna.avif": "ItemLasagna",
        "butter_chicken.avif": "ItemButterChicken", "tikka_masala.png": "ItemChickenTikka"
    ]
    static let products: [StoreProduct] = {
        guard let url = Bundle.main.url(forResource: "food_data", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let source = try? JSONDecoder().decode([String: FoodData].self, from: data) else { return [] }
        return source.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }.map { item in
            let stockStatus = item.stock == 0 ? "Out of Stock" : (Double(item.stock) / Double(max(item.quantity, 1)) <= 0.25 ? "Low Stock" : "In Stock")
            return StoreProduct(name: item.name, image: imageNames[item.img] ?? "ItemStrawberries", price: String(format: "$%.2f", item.price), stock: stockStatus, category: item.type, isAvailable: item.stock > 0)
        }
    }()

    static func availability(for ingredients: [String]) -> String {
        guard !ingredients.isEmpty else { return "No ingredients listed" }
        let availableCount = ingredients.filter { ingredient in
            products.contains { product in
                ingredient.localizedCaseInsensitiveContains(product.name) && product.isAvailable
            }
        }.count
        return availableCount == ingredients.count ? "All ingredients available" : "\(availableCount) of \(ingredients.count) ingredients available"
    }
}

private struct UserReview: Identifiable {
    let id = UUID()
    let recipe: Recipe
    let rating: Int
    let details: String
    let imageData: Data?
}

struct RecipeHub: View {
    @State private var search = ""
    @State private var showFilters = false
    @State private var selectedRecipe: Recipe?
    @State private var selectedStoreProduct: StoreProduct?
    @State private var fullRecipe: Recipe?
    @State private var reviewingFullRecipe: Recipe?
    @State private var recipeDetailTab = "Details"
    @State private var submittedReviews: [UserReview] = []
    @State private var postedRecipes: [Recipe] = []
    @State private var includeIngredient = ""
    @State private var draftIncludeIngredient = ""
    @State private var maxTime = "Any time"
    @State private var draftMaxTime = "Any time"
    @State private var taste = "No preference"
    @State private var draftTaste = "No preference"
    @State private var budget = ""
    @State private var draftBudget = ""
    @State private var experience = "Beginner"
    @State private var draftExperience = "Beginner"
    @State private var avoid = ""
    @State private var draftAvoid = ""
    @State private var saved: Set<String> = ["ramen", "pancakes"]
    @State private var selectedTab = "recipes"
    @State private var showBookmarkList = false
    @State private var createdLists: [String] = []

    private let recipes = RecipeDataStore.recipes + [
        Recipe(id: "chipotle", title: "DIY Chipotle Bowl", image: "ChipotleBowl", rating: "5.0", reviews: 0, time: "35 min", difficulty: "Beginner", availability: "All ingredients available", ingredients: ["Rice", "Chicken", "Beans"])
    ]

    private var bookmarkRecipes: [Recipe] {
        recipes + [
            Recipe(id: "chicken-pasta", title: "Chicken Alfredo Pasta", image: "BookmarkChickenPasta", rating: "4.9", reviews: 93, time: "35 min", difficulty: "Intermediate", availability: "All ingredients available", ingredients: ["Chicken", "Pasta", "Cream"]),
            Recipe(id: "chicken-plate", title: "Roasted Chicken", image: "BookmarkChickenPlate", rating: "4.8", reviews: 38, time: "45 min", difficulty: "Intermediate", availability: "All ingredients available", ingredients: ["Chicken", "Potatoes", "Greens"]),
            Recipe(id: "honey-soy", title: "Honey Soy Chicken & Rice", image: "HoneySoyChicken", rating: "5.0", reviews: 0, time: "40 min", difficulty: "Beginner", availability: "All ingredients available", ingredients: ["Chicken", "Rice", "Honey"])
        ]
    }

    private var visibleRecipes: [Recipe] {
        recipes.filter { recipe in
            (search.isEmpty || recipe.title.localizedCaseInsensitiveContains(search)) &&
            (includeIngredient.isEmpty || recipe.ingredients.contains { $0.localizedCaseInsensitiveContains(includeIngredient) }) &&
            (maxTime == "Any time" || (maxTime == "Under 15 min" ? minutes(recipe.time) < 15 : minutes(recipe.time) <= 30)) &&
            (avoid.isEmpty || !recipe.ingredients.contains { $0.localizedCaseInsensitiveContains(avoid) })
        }
    }
    private func minutes(_ text: String) -> Int { text.contains("hr") ? 90 : Int(text.components(separatedBy: " ").first ?? "0") ?? 0 }

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.width < 600
            VStack(spacing: 0) {
                if selectedTab == "profile" {
                    ProfileScreen(recipes: bookmarkRecipes, submittedReviews: $submittedReviews, postedRecipes: $postedRecipes)
                } else {
                ScrollView {
                    if selectedTab == "home" {
                        HomeStoreView(selectedProduct: $selectedStoreProduct)
                    } else if selectedTab == "saved" {
                        BookmarksScreen(
                            savedRecipes: bookmarkRecipes.filter { saved.contains($0.id) },
                            listRecipes: ["pizza", "chicken-pasta", "onion-rings", "ramen"].compactMap { id in bookmarkRecipes.first { $0.id == id } },
                            showList: $showBookmarkList,
                            extraLists: createdLists,
                            createList: { name in createdLists.append(name) },
                            openRecipe: { showRecipe($0) },
                            openFullRecipe: { fullRecipe = $0 }
                        )
                    } else {
                    VStack(spacing: 0) {
                        header(compact: compact)
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 10) {
                                HStack(spacing: 9) {
                                    Image(systemName: "magnifyingglass").foregroundStyle(RecipeStyle.brown)
                                    TextField("Search recipes...", text: $search).textFieldStyle(.plain)
                                }
                                .padding(.horizontal, 13).frame(height: 42).background(.white, in: RoundedRectangle(cornerRadius: 9))
                                Button { openFilters() } label: {
                                    Image(systemName: "slider.horizontal.3").font(.system(size: 17, weight: .medium)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 44, height: 42).background(.white, in: RoundedRectangle(cornerRadius: 9))
                                }.buttonStyle(.plain).accessibilityLabel("Open filters")
                            }
                            if !includeIngredient.isEmpty {
                                HStack(spacing: 7) {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(RecipeStyle.green)
                                    Text("Filters applied").font(.system(size: 13, weight: .semibold)).foregroundStyle(RecipeStyle.green)
                                    Text("·  \(includeIngredient)").font(.system(size: 13)).foregroundStyle(RecipeStyle.darkBrown)
                                    Spacer()
                                    Button("Clear") { includeIngredient = "" }.font(.system(size: 12, weight: .semibold)).foregroundStyle(RecipeStyle.green).buttonStyle(.plain)
                                }.padding(12).background(.white, in: RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(RecipeStyle.green.opacity(0.5), lineWidth: 1))
                            }
                            HStack(alignment: .firstTextBaseline) {
                                Text(includeIngredient.isEmpty ? "Popular recipes" : "Recipes with \(includeIngredient)").font(.system(size: 22, weight: .bold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                                Spacer()
                                Text("\(visibleRecipes.count) recipes").font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                            LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                                ForEach(visibleRecipes) { recipe in
                                    RecipeCard(recipe: recipe, isSaved: saved.contains(recipe.id), toggleSaved: { toggleSaved(recipe) }, open: { showRecipe(recipe) })
                                }
                            }
                            if visibleRecipes.isEmpty { Text("No recipes match those filters.").font(.system(size: 14)).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 35) }
                        }
                        .padding(.horizontal, compact ? 16 : 28).padding(.top, 16).padding(.bottom, 24)
                        .frame(maxWidth: 720).frame(maxWidth: .infinity)
                    }
                    }
                }.background((selectedTab == "home" || selectedTab == "saved") ? Color.white : RecipeStyle.cream)
                }
                bottomBar
            }
            .background((selectedTab == "home" || selectedTab == "saved" || selectedTab == "profile") ? Color.white : RecipeStyle.cream)
            .overlay {
                if let product = selectedStoreProduct {
                    overlayBackground { selectedStoreProduct = nil }
                    StoreProductPopup(product: product, close: { selectedStoreProduct = nil }).offset(y: -55)
                } else if let recipe = reviewingFullRecipe {
                    ReviewRecipePage(recipe: recipe, close: { reviewingFullRecipe = nil }, submit: { rating, details, imageData in
                        submittedReviews.insert(UserReview(recipe: recipe, rating: rating, details: details, imageData: imageData), at: 0)
                        reviewingFullRecipe = nil
                        if selectedRecipe?.id == recipe.id {
                            recipeDetailTab = "Reviews"
                        } else {
                            fullRecipe = nil
                            selectedRecipe = nil
                            selectedTab = "profile"
                        }
                    })
                } else if let recipe = fullRecipe {
                    ProfileRecipePage(recipe: recipe, back: { fullRecipe = nil }, review: { reviewingFullRecipe = recipe })
                } else if showFilters {
                    overlayBackground { showFilters = false }
                    FilterPanel(includeIngredient: $draftIncludeIngredient, maxTime: $draftMaxTime, taste: $draftTaste, budget: $draftBudget, experience: $draftExperience, avoid: $draftAvoid, close: { showFilters = false }, reset: resetFilters, apply: applyFilters)
                } else if let recipe = selectedRecipe {
                    overlayBackground { selectedRecipe = nil }
                    RecipeDetail(recipe: recipe, submittedReviews: submittedReviews, tab: $recipeDetailTab, close: { selectedRecipe = nil }, viewFullRecipe: { fullRecipe = recipe }, addReview: { reviewingFullRecipe = recipe })
                }
            }
            .animation(.easeInOut(duration: 0.2), value: showFilters)
            .animation(.easeInOut(duration: 0.2), value: selectedRecipe?.id)
        }
        .preferredColorScheme(.light)
        .modifier(PhoneStatusBarVisibility())
    }

    private func header(compact: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                Text("HILLSIDE COOKS").font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2).foregroundStyle(RecipeStyle.gold)
                Text("Recipe Hub").font(.system(size: 34, weight: .bold, design: .serif)).foregroundStyle(.white)
                Text("Find your next favorite meal").font(.system(size: 13)).foregroundStyle(.white.opacity(0.87))
            }
            Spacer(minLength: 0)
            Button { selectedTab = "profile" } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 23))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open profile")
        }
        .padding(.horizontal, compact ? 18 : 30).padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading).background(RecipeStyle.brown)
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            tab("Home", icon: "house", id: "home")
            tab("Recipe Hub", icon: "book.closed.fill", id: "recipes")
            tab("Bookmarks", icon: "bookmark", id: "saved")
            tab("Profile", icon: "person.crop.circle", id: "profile")
        }
        .padding(.horizontal, 28).frame(height: 94).background(RecipeStyle.brown.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.18)).frame(height: 1) }
    }
    private func tab(_ title: String, icon: String, id: String) -> some View {
        Button { selectedTab = id; if id == "saved" { search = ""; showBookmarkList = false } else if id == "recipes" { search = "" } } label: {
            Image(systemName: icon).font(.system(size: 23, weight: .medium)).foregroundStyle(.white)
                .frame(width: selectedTab == id ? 61 : 44, height: selectedTab == id ? 61 : 44)
                .background(selectedTab == id ? Color(red: 0.78, green: 0.68, blue: 0.55) : .clear, in: Circle())
                .frame(maxWidth: .infinity)
        }.buttonStyle(.plain).accessibilityLabel(title)
    }
    private func toggleSaved(_ recipe: Recipe) { if saved.contains(recipe.id) { saved.remove(recipe.id) } else { saved.insert(recipe.id) } }
    private func showRecipe(_ recipe: Recipe) { recipeDetailTab = "Details"; selectedRecipe = recipe }
    private func openFilters() {
        draftIncludeIngredient = includeIngredient
        draftMaxTime = maxTime
        draftTaste = taste
        draftBudget = budget
        draftExperience = experience
        draftAvoid = avoid
        showFilters = true
    }
    private func resetFilters() {
        draftIncludeIngredient = ""
        draftMaxTime = "Any time"
        draftTaste = "No preference"
        draftBudget = ""
        draftExperience = "Beginner"
        draftAvoid = ""
    }
    private func applyFilters() {
        includeIngredient = draftIncludeIngredient
        maxTime = draftMaxTime
        taste = draftTaste
        budget = draftBudget
        experience = draftExperience
        avoid = draftAvoid
        showFilters = false
    }
    @ViewBuilder private func overlayBackground(action: @escaping () -> Void) -> some View {
        Color.black.opacity(0.48).ignoresSafeArea().onTapGesture(perform: action)
    }
}

private struct RecipeCard: View {
    let recipe: Recipe
    let isSaved: Bool
    let toggleSaved: () -> Void
    let open: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Image(recipe.image).resizable().scaledToFill().frame(maxWidth: .infinity).frame(height: 100).clipped()
                Button(action: toggleSaved) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 29, height: 29).background(.white.opacity(0.95), in: Circle())
                }.buttonStyle(.plain).padding(7).accessibilityLabel(isSaved ? "Remove bookmark" : "Save recipe")
            }
            Button(action: open) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(recipe.title).font(.system(size: 14, weight: .semibold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(2).frame(height: 34, alignment: .topLeading)
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill").foregroundStyle(RecipeStyle.gold)
                        Text(recipe.rating).fontWeight(.semibold).foregroundStyle(RecipeStyle.darkBrown)
                        Text("(\(recipe.reviews))").foregroundStyle(.secondary)
                    }.font(.system(size: 10))
                    HStack(spacing: 4) {
                        Image(systemName: "clock"); Text(recipe.time); Text("·"); Text(recipe.difficulty)
                    }.font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                    Text(recipe.availability).font(.system(size: 9, weight: .medium)).foregroundStyle(RecipeStyle.green).lineLimit(1)
                }.padding(9).frame(maxWidth: .infinity, alignment: .leading)
            }.buttonStyle(.plain)
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 10)).clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(RecipeStyle.line, lineWidth: 0.8))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct PhoneStatusBarVisibility: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
#if os(iOS)
        content.statusBarHidden(false)
#else
        content
#endif
    }
}

private struct StoreProduct: Identifiable {
    let name: String
    let image: String
    let price: String
    let stock: String
    let category: String
    let isAvailable: Bool
    var id: String { name }
}

private struct HomeStoreView: View {
    @Binding var selectedProduct: StoreProduct?
    @State private var searchText = ""
    @State private var selectedCategory: String?

    private var allProducts: [StoreProduct] { FoodDataStore.products }
    private var recent: [StoreProduct] {
        ["Strawberries", "Spinach", "Alani"].compactMap { name in allProducts.first { $0.name == name } }
    }
    private var categories: [(String, [StoreProduct])] {
        let preferredOrder = ["Produce", "Cooking", "Drinks", "Instant Meals"]
        return preferredOrder.compactMap { category in
            let products = allProducts.filter { $0.category == category }
            return products.isEmpty ? nil : (category, products)
        }
    }

    private var searchedProducts: [StoreProduct] {
        searchText.isEmpty ? recent : allProducts.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        Group {
            if let selectedCategory {
                categoryPage(selectedCategory)
            } else {
                homePage
            }
        }
        .frame(maxWidth: 402, minHeight: 758, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(.white)
        .animation(.easeInOut(duration: 0.18), value: selectedCategory)
    }

    private var homePage: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("Welcome, Steven!").font(.system(size: 34, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).frame(maxWidth: .infinity)
            HStack(spacing: 14) {
                Image(systemName: "creditcard").font(.system(size: 27)).foregroundStyle(.white)
                Text("$344.28 on your campus card").font(.system(size: 14)).foregroundStyle(.white)
                Spacer(minLength: 0)
            }.padding(.horizontal, 18).frame(height: 66).background(Color(red: 0.57, green: 0.62, blue: 0.51))
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").font(.system(size: 17)).foregroundStyle(RecipeStyle.brown)
                TextField("Search Item", text: $searchText).font(.system(size: 14)).textFieldStyle(.plain)
            }.padding(.horizontal, 20).frame(height: 44).overlay(Rectangle().stroke(RecipeStyle.darkBrown, lineWidth: 1.4))
            if searchText.isEmpty {
                StoreShelf(title: "Recently Viewed", products: recent, showArrow: false, openCategory: {}, openProduct: { selectedProduct = $0 })
                ForEach(categories, id: \.0) { title, products in
                    StoreShelf(title: title, products: products, showArrow: true, openCategory: { selectedCategory = title }, openProduct: { selectedProduct = $0 })
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Search Results").font(.system(size: 22, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 17), GridItem(.flexible(), spacing: 17)], alignment: .leading, spacing: 20) {
                        ForEach(searchedProducts) { product in StoreProductCard(product: product, open: { selectedProduct = product }) }
                    }
                    if searchedProducts.isEmpty { Text("No items found.").font(.system(size: 14)).foregroundStyle(.secondary).padding(.vertical, 20) }
                }
            }
        }
        .padding(.horizontal, 40).padding(.top, 26).padding(.bottom, 24)
    }

    private func categoryPage(_ categoryName: String) -> some View {
        let products = categories.first(where: { $0.0 == categoryName })?.1 ?? []
        return VStack(spacing: 0) {
            ProfilePageHeader(title: categoryName, back: { selectedCategory = nil }).padding(.horizontal, 40).padding(.top, 26).padding(.bottom, 10)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 33), GridItem(.flexible(), spacing: 0)], alignment: .leading, spacing: 20) {
                ForEach(products) { product in StoreProductCard(product: product, cardWidth: 140, open: { selectedProduct = product }) }
            }
            .padding(.horizontal, 40).padding(.top, 26).padding(.bottom, 20)
            Spacer(minLength: 0)
        }
    }

}

private struct StoreProductPopup: View {
    let product: StoreProduct
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(product.name).font(.system(size: 22, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                Spacer()
                Button(action: close) { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 28, height: 28).background(RecipeStyle.cream, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Close item")
            }
            Image(product.image).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 180)
            HStack { Text(product.price).font(.system(size: 18, weight: .bold)); Spacer(); StockBadge(status: product.stock) }
            Button(action: close) { Text("Done").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 11).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 7)) }.buttonStyle(.plain)
        }
        .padding(18).frame(maxWidth: 330)
        .background(.white, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.2), radius: 18, y: 8)
        .padding(.horizontal, 24)
    }
}

private struct StoreShelf: View {
    let title: String
    let products: [StoreProduct]
    let showArrow: Bool
    let openCategory: () -> Void
    let openProduct: (StoreProduct) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showArrow {
                Button(action: openCategory) { HStack(spacing: 7) { Text(title); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)) }.font(.system(size: 20, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown) }.buttonStyle(.plain)
            } else {
                Text(title).font(.system(size: 20, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) { ForEach(products) { product in StoreProductCard(product: product) { openProduct(product) } } }
            }
        }
    }
}

private struct StoreProductCard: View {
    let product: StoreProduct
    var cardWidth: CGFloat = 148
    let open: () -> Void
    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 5) {
                Text(product.name).font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1).minimumScaleFactor(0.85).frame(maxWidth: .infinity, alignment: .leading)
                Image(product.image).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 76)
                HStack(alignment: .center, spacing: 3) {
                    Text(product.price).font(.system(size: 14, weight: .bold)).foregroundStyle(RecipeStyle.darkBrown)
                    Spacer(minLength: 0)
                    StockBadge(status: product.stock)
                }
            }.padding(.horizontal, 9).padding(.vertical, 9).frame(width: cardWidth, height: 154, alignment: .topLeading).overlay(Rectangle().stroke(RecipeStyle.darkBrown, lineWidth: 1.4))
        }.buttonStyle(.plain)
    }
}

private struct StockBadge: View {
    let status: String
    private var tint: Color { status == "In Stock" ? Color(red: 0.19, green: 0.81, blue: 0.16) : status == "Low Stock" ? Color(red: 0.96, green: 0.72, blue: 0.38) : Color(red: 0.97, green: 0.24, blue: 0.24) }
    var body: some View {
        Text(status).font(.system(size: 9, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 5).padding(.vertical, 3).background(tint, in: RoundedRectangle(cornerRadius: 4)).lineLimit(1)
    }
}

private struct ProfileScreen: View {
    let recipes: [Recipe]
    @Binding var submittedReviews: [UserReview]
    @Binding var postedRecipes: [Recipe]
    @State private var page = "profile"
    @State private var activeRecipeID = "pancakes"
    @State private var privateAccount = false
    @State private var notifications = true
    @State private var name = "Steven Reed"
    @State private var username = "stevenreed"
    @State private var biography = "Class of 2027 - I’ll literally cook anything"
    @State private var email = "sreed23@u.rochester.edu"

    private var allRecipes: [Recipe] { recipes + postedRecipes }
    private var activeRecipe: Recipe { allRecipes.first { $0.id == activeRecipeID } ?? recipes[0] }
    private func openRecipe(_ recipe: Recipe) { activeRecipeID = recipe.id; page = "original" }

    var body: some View {
        Group {
            switch page {
            case "settings": ScrollView { settingsPage }
            case "original": ProfileRecipePage(recipe: activeRecipe, back: { page = "profile" }, review: { page = "review" })
            case "post": PostRecipePage(close: { page = "profile" }, submit: { title, details, prep, cook, kitchenware, ingredients, steps, imageData in
                let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedTitle.isEmpty else { return }
                let totalMinutes = (Int(prep.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()) ?? 0) + (Int(cook.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()) ?? 0)
                let newRecipe = Recipe(id: "user-\(UUID().uuidString)", title: trimmedTitle, image: "Pancakes", rating: "New", reviews: 0, time: totalMinutes > 0 ? "\(totalMinutes) min" : "Time not set", difficulty: "Beginner", availability: "Your original recipe", ingredients: ingredients.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, prepTime: prep, cookTime: cook, customSteps: steps.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n\n"), customDetails: details.trimmingCharacters(in: .whitespacesAndNewlines), customKitchenware: kitchenware.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, customImageData: imageData)
                postedRecipes.insert(newRecipe, at: 0)
                activeRecipeID = newRecipe.id
                page = "profile"
            })
            case "review": ReviewRecipePage(recipe: activeRecipe, close: { page = "original" }, submit: { rating, details, imageData in
                submittedReviews.insert(UserReview(recipe: activeRecipe, rating: rating, details: details, imageData: imageData), at: 0)
                page = "profile"
            })
            default: ScrollView { profilePage }
            }
        }
        .frame(maxWidth: 402, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(.white)
    }

    private var profilePage: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack { Spacer(); Button { page = "settings" } label: { Image(systemName: "gearshape.fill").font(.system(size: 27)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 40, height: 40) }.buttonStyle(.plain).accessibilityLabel("Settings") }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image("ProfileAvatar").resizable().scaledToFill().frame(width: 70, height: 70).clipShape(Circle()).overlay(Circle().stroke(RecipeStyle.brown, lineWidth: 2))
                    VStack(alignment: .leading, spacing: 10) {
                        Text(name).font(.system(size: 34, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                        HStack(spacing: 20) { followerCount("24", "Followers"); followerCount("28", "Following") }
                    }
                }
                Text(biography).font(.system(size: 14)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(2)
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Original Recipes").font(.system(size: 22, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    Spacer()
                    Button { page = "post" } label: {
                        Label("Post", systemImage: "plus")
                            .font(.system(size: 14, weight: .semibold, design: .serif))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background(RecipeStyle.green, in: Capsule())
                    }.buttonStyle(.plain)
                        .accessibilityLabel("Post a recipe")
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(["pancakes", "ramen", "honey-soy"], id: \.self) { id in
                            if let recipe = recipes.first(where: { $0.id == id }) { ProfileRecipeCard(recipe: recipe) { openRecipe(recipe) } }
                        }
                        ForEach(postedRecipes) { recipe in ProfileRecipeCard(recipe: recipe) { openRecipe(recipe) } }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Reviews").font(.system(size: 22, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    Spacer()
                    Button { page = "review" } label: {
                        Label("Add review", systemImage: "plus")
                            .font(.system(size: 13, weight: .semibold, design: .serif))
                            .foregroundStyle(RecipeStyle.green)
                    }.buttonStyle(.plain)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(submittedReviews) { review in
                            UserReviewCard(review: review) { openRecipe(review.recipe) }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 40).padding(.top, 5).padding(.bottom, 30)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func followerCount(_ count: String, _ label: String) -> some View {
        HStack(spacing: 3) { Text(count).fontWeight(.bold); Text(label) }.font(.system(size: 14)).foregroundStyle(RecipeStyle.darkBrown)
    }

    private var settingsPage: some View {
        VStack(spacing: 15) {
            ProfilePageHeader(title: "Settings", back: { page = "profile" })
            Image("ProfileAvatar").resizable().scaledToFill().frame(width: 108, height: 108).clipShape(Circle()).overlay(Circle().stroke(RecipeStyle.brown, lineWidth: 2)).padding(.top, 30).padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 12) {
                profileField("Name", text: $name)
                profileField("Username", text: $username)
                profileField("Biography", text: $biography)
                profileField("Email", text: $email)
                Toggle("Private Account", isOn: $privateAccount).tint(RecipeStyle.green).font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                Toggle("Enable Notifications", isOn: $notifications).tint(RecipeStyle.green).font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
            }
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 40).padding(.top, 5).padding(.bottom, 24)
    }

    private func profileField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 15, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
            TextField(title, text: text).font(.system(size: 13)).textFieldStyle(.plain).padding(.horizontal, 9).padding(.vertical, 7).background(.white, in: RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown, lineWidth: 0.8))
        }
    }

}

private struct ProfilePageHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack {
            Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold)).foregroundStyle(RecipeStyle.brown).frame(width: 24, height: 30) }.buttonStyle(.plain).accessibilityLabel("Back")
            Spacer()
            Text(title).font(.system(size: 34, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1).minimumScaleFactor(0.75)
            Spacer()
            Color.clear.frame(width: 24, height: 30)
        }
    }
}

private struct ProfileRecipeCard: View {
    let recipe: Recipe
    let open: () -> Void
    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 3) {
                    Text(recipe.title).font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).frame(height: 40, alignment: .topLeading)
                    Image(systemName: "bookmark").font(.system(size: 12)).foregroundStyle(RecipeStyle.brown)
                }
                UserReviewPhoto(data: recipe.customImageData, fallback: recipe.image).frame(width: 120, height: 90).clipped().overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 0.8))
                HStack(spacing: 3) {
                    if let score = Double(recipe.rating) {
                        Text(recipe.rating).font(.system(size: 10)).foregroundStyle(RecipeStyle.darkBrown)
                        ratingStars(score, size: 11)
                    } else {
                        Text("New recipe").font(.system(size: 10, weight: .medium)).foregroundStyle(RecipeStyle.green)
                    }
                    Spacer(minLength: 1)
                    if recipe.reviews > 0 { Text("(\(recipe.reviews))").font(.system(size: 9)).foregroundStyle(RecipeStyle.darkBrown) }
                }.frame(width: 120)
            }.padding(10).frame(width: 144, height: 178, alignment: .topLeading).overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 1.5))
        }.buttonStyle(.plain)
    }
}

private struct UserReviewCard: View {
    let review: UserReview
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack(alignment: .bottomLeading) {
                    UserReviewPhoto(data: review.imageData ?? review.recipe.customImageData, fallback: review.recipe.image)
                        .frame(width: 158, height: 94)
                        .clipped()
                    HStack(spacing: 2) {
                        ForEach(1...5, id: \.self) { star in
                            Image(systemName: star <= review.rating ? "star.fill" : "star")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(RecipeStyle.gold)
                        }
                    }
                    .padding(.horizontal, 7).padding(.vertical, 5)
                    .background(.white.opacity(0.95), in: Capsule())
                    .padding(6)
                }
                Text(review.recipe.title)
                    .font(.system(size: 14, weight: .regular, design: .serif))
                    .foregroundStyle(RecipeStyle.darkBrown)
                    .lineLimit(1)
                Text(review.details.isEmpty ? "Rated \(review.rating) out of 5" : review.details)
                    .font(.system(size: 11))
                    .foregroundStyle(RecipeStyle.darkBrown)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
            }
            .padding(9)
            .frame(width: 178, height: 180, alignment: .topLeading)
            .background(.white)
            .overlay(Rectangle().stroke(RecipeStyle.darkBrown, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review of \(review.recipe.title), \(review.rating) out of 5 stars")
    }
}

private struct UserReviewPhoto: View {
    let data: Data?
    let fallback: String

    var body: some View {
        Group {
            if let data, let image = platformImage(data) {
                image.resizable().scaledToFill()
            } else {
                Image(fallback).resizable().scaledToFill()
            }
        }
    }

    private func platformImage(_ data: Data) -> Image? {
#if os(iOS)
        guard let image = UIImage(data: data) else { return nil }
        return Image(uiImage: image)
#elseif os(macOS)
        guard let image = NSImage(data: data) else { return nil }
        return Image(nsImage: image)
#else
        return nil
#endif
    }
}

private func ratingStars(_ rating: Double, size: CGFloat) -> some View {
    HStack(spacing: 1) {
        ForEach(1...5, id: \.self) { value in
            let threshold = Double(value)
            let symbol = rating >= threshold ? "star.fill" : (rating >= threshold - 0.5 ? "star.leadinghalf.filled" : "star")
            Image(systemName: symbol).font(.system(size: size)).foregroundStyle(RecipeStyle.gold)
        }
    }
}

private struct ProfileRecipePage: View {
    let recipe: Recipe
    let back: () -> Void
    let review: () -> Void
    @State private var bookmarked = true
    private var timing: (String, String, String) {
        if let prep = recipe.prepTime, let cook = recipe.cookTime { return (prep, cook, recipe.time) }
        switch recipe.id {
        case "pancakes": return ("30 min", "10 min", "40 min")
        case "honey-soy": return ("15 min", "25 min", "40 min")
        case "ramen": return ("2 min", "8 min", "10 min")
        case "pizza": return ("30 min", "30 min", "1 hr")
        case "chicken-pasta": return ("15 min", "20 min", "35 min")
        case "onion-rings": return ("10 min", "15 min", "25 min")
        case "chicken-plate": return ("15 min", "30 min", "45 min")
        case let id where id.hasPrefix("user-"): return (recipe.prepTime ?? "15", recipe.cookTime ?? "20", recipe.time)
        default: return ("15 min", "20 min", recipe.time)
        }
    }
    private var ingredientsText: String {
        if !recipe.ingredients.isEmpty { return recipe.ingredients.joined(separator: "\n") }
        switch recipe.id {
        case "pancakes": return "1 1/2 cup flour\n3 1/2 tsp baking powder\n1 tbsp white sugar\n1/4 tsp salt\n1 1/4 cup milk\n3 tbsp melted butter\n1 egg\n1/2 cup berries"
        case "honey-soy": return "Chicken\nRice\nSoy sauce\nHoney\nGarlic"
        case "ramen": return "Buldak ramen\nWater\nEggs (optional)"
        case "pizza": return "3 cups flour\nMozzarella cheese\nWarm water\nYeast\nSalt\nTomatoes\nBlack pepper"
        default: return recipe.ingredients.joined(separator: "\n")
        }
    }
    private var stepsText: String {
        if let steps = recipe.customSteps, !steps.isEmpty { return steps }
        switch recipe.id {
        case "pancakes": return "Put flour, baking powder, sugar, and salt together in a large bowl. Make a well in the center and add milk, melted butter, and egg; mix until smooth. Heat a lightly oiled griddle or pan over medium-high heat. Pour about 1/4 cup batter for each pancake; cook until bubbles form and the edges are dry, about 2 to 3 minutes. Flip and cook until browned on the other side. Repeat with remaining batter. Serve and enjoy!"
        case "honey-soy": return "Cook the rice. Sear the chicken until golden and cooked through. Stir together soy sauce, honey, and garlic, then simmer with the chicken until glazed. Serve over rice."
        case "ramen": return "Bring water to a boil and cook the ramen noodles. Drain, reserving a little cooking water. Stir in the sauce until coated. Top with a cooked egg and serve hot."
        case "pizza": return "Preheat the oven to 475°F. Mix warm water, yeast, and sugar. Add flour and salt, then knead until smooth. Spread the dough, add tomato sauce and mozzarella, and bake until the crust is golden and the cheese is bubbling."
        case "chicken-pasta": return "Cook the pasta until tender. Sear the chicken until cooked through. Stir together the cream sauce, add the pasta and chicken, and toss until coated."
        case "onion-rings": return "Slice the onions into rings. Coat them in seasoned batter, then fry in hot oil until crisp and golden. Drain briefly and serve warm."
        case "chicken-plate": return "Season the chicken and roast until golden and cooked through. Prepare the potatoes and greens, then serve them alongside the chicken."
        default: return recipe.customSteps?.isEmpty == false ? (recipe.customSteps ?? "") : "Prepare the ingredients, cook until tender, and serve warm."
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            ProfilePageHeader(title: recipe.title, back: back).padding(.horizontal, 40).padding(.top, 26).padding(.bottom, 15)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    UserReviewPhoto(data: recipe.customImageData, fallback: recipe.image).frame(height: 212).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(RecipeStyle.brown, lineWidth: 2))
                    HStack {
                        Button { bookmarked.toggle() } label: { Image(systemName: bookmarked ? "bookmark.fill" : "bookmark").font(.system(size: 20)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 30, height: 30) }.buttonStyle(.plain)
                        ShareLink(item: recipe.title) { Image(systemName: "square.and.arrow.up").font(.system(size: 20)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 30, height: 30) }
                        Spacer()
                        Button(action: review) { Text("Add My Review").font(.system(size: 13, weight: .regular, design: .serif)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 30).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 5)) }.buttonStyle(.plain)
                    }
                    HStack(spacing: 5) {
                        Text(recipe.rating).font(.system(size: 18, weight: .semibold))
                        if let score = Double(recipe.rating) { ratingStars(score, size: 17) }
                        Text("(\(recipe.reviews) ratings)").font(.system(size: 14))
                    }.foregroundStyle(RecipeStyle.darkBrown)
                    HStack { timeValue("Prep.", timing.0); timeValue("Cook", timing.1); timeValue("Total", timing.2) }
                    if let details = recipe.customDetails, !details.isEmpty { profileSection("About") { Text(details).font(.system(size: 13)).foregroundStyle(RecipeStyle.darkBrown).fixedSize(horizontal: false, vertical: true) } }
                    if !recipe.customKitchenware.isEmpty {
                        profileSection("Kitchenware Needed") {
                            Text(recipe.customKitchenware.joined(separator: "\n"))
                                .font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown)
                        }
                    }
                    profileSection("Ingredients") { Text(ingredientsText).font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown) }
                    profileSection("Steps") { Text(stepsText).font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown).fixedSize(horizontal: false, vertical: true) }
                    profileSection("Reviews") { HStack(spacing: 10) { ForEach(0..<3) { _ in RoundedRectangle(cornerRadius: 8).fill(RecipeStyle.cream).frame(width: 78, height: 78) } } }
                }.padding(.horizontal, 40).padding(.top, 25).padding(.bottom, 24)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(.white)
    }
    private func timeValue(_ name: String, _ time: String) -> some View { HStack(spacing: 4) { Text(name).fontWeight(.semibold); Text(time) }.font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown) }
    @ViewBuilder private func profileSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { VStack(alignment: .leading, spacing: 5) { Text(title).font(.system(size: 18, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown); content() }.frame(maxWidth: .infinity, alignment: .leading) }
}

private struct PostRecipePage: View {
    let close: () -> Void
    let submit: (String, String, String, String, [String], [String], [String], Data?) -> Void
    @State private var title = ""
    @State private var details = ""
    @State private var preparation = ""
    @State private var cook = ""
    @State private var photoName = ""
    @State private var photoData: Data?
    @State private var ingredients = ["Ingredient 1"]
    @State private var kitchenware = ["Kitchenware 1"]
    @State private var steps = ["This is step one.", ""]
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: 30, height: 30)
                Spacer()
                Text("Post a Recipe").font(.system(size: 34, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                Button(action: close) { Image("PostCloseIcon").resizable().scaledToFit().frame(width: 22, height: 22).frame(width: 30, height: 30) }.buttonStyle(.plain).accessibilityLabel("Close recipe form")
            }
            .padding(.horizontal, 40).padding(.top, 14).padding(.bottom, 34)
            ScrollView { VStack(alignment: .leading, spacing: 10) {
                labeledField("Recipe Title", text: $title, placeholder: "Type here...")
                ImageUploadButton(photoName: $photoName, onImageData: { photoData = $0 }, iconName: "PostUploadIcon")
                labeledField("Details", text: $details, placeholder: "Type here...", multiline: true)
                labeledField("Preparation Time", text: $preparation, placeholder: "Type here...")
                labeledField("Cook Time", text: $cook, placeholder: "Type here...")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kitchenware Needed").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    ForEach(kitchenware.indices, id: \.self) { i in removableField($kitchenware[i], placeholder: "Kitchenware \(i + 1)") { kitchenware.remove(at: i) } }
                    addFieldButton("Add kitchenware") { kitchenware.append("") }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ingredients").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    ForEach(ingredients.indices, id: \.self) { i in removableField($ingredients[i], placeholder: "Ingredient \(i + 1)") { ingredients.remove(at: i) } }
                    addFieldButton("Add an ingredient") { ingredients.append("") }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Steps").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    ForEach(steps.indices, id: \.self) { i in
                        if i == 0 {
                            HStack(spacing: 5) { Text("1.").font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown); TextField("Type here...", text: $steps[i]).textFieldStyle(.plain).font(.system(size: 12)) }
                        } else {
                            HStack(spacing: 5) { Text("\(i + 1).").font(.system(size: 12)).foregroundStyle(RecipeStyle.brown); TextField("Type here...", text: $steps[i]).textFieldStyle(.plain).font(.system(size: 12)) }
                                .padding(7).overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown.opacity(0.55), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3])))
                        }
                    }
                    addFieldButton("Add a step") { steps.append("") }
                }
            }.padding(.horizontal, 40).padding(.bottom, 15) }
            HStack(spacing: 20) {
                Button(action: close) { Text("Save Draft").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.green).frame(width: 110, height: 36).overlay(Rectangle().stroke(RecipeStyle.green, lineWidth: 2)) }.buttonStyle(.plain)
                Button { submit(title, details, preparation, cook, kitchenware, ingredients, steps, photoData) } label: { Text("Post").font(.system(size: 18, design: .serif)).foregroundStyle(.white).frame(width: 110, height: 36).background(RecipeStyle.green) }.buttonStyle(.plain).disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.frame(maxWidth: .infinity, alignment: .trailing).padding(.horizontal, 40).padding(.bottom, 12)
        }
        .frame(maxWidth: 402, maxHeight: .infinity, alignment: .top)
        .background(.white)
    }

    private func removableField(_ text: Binding<String>, placeholder: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 5) {
            TextField(placeholder, text: text).textFieldStyle(.plain).font(.system(size: 12))
            Button(action: remove) { Image("PostRemoveIcon").resizable().scaledToFit().frame(width: 11, height: 11) }.buttonStyle(.plain).accessibilityLabel("Remove \(placeholder)")
        }
        .padding(.horizontal, 7).padding(.vertical, 4)
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown, lineWidth: 0.8))
    }

    private func addFieldButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image("PostAddIcon").resizable().scaledToFit().frame(width: 9, height: 9)
            }
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .padding(.horizontal, 7).padding(.vertical, 4)
                .background(Color(red: 196.0 / 255, green: 171.0 / 255, blue: 152.0 / 255), in: RoundedRectangle(cornerRadius: 5))
        }.buttonStyle(.plain)
    }
}

private struct ReviewRecipePage: View {
    let recipe: Recipe
    let close: () -> Void
    let submit: (Int, String, Data?) -> Void
    @State private var rating = 0
    @State private var details = ""
    @State private var photoName = ""
    @State private var photoData: Data?
    var body: some View {
        VStack(spacing: 0) {
            ProfilePageHeader(title: "Review a Recipe", back: close).padding(.horizontal, 40).padding(.top, 26).padding(.bottom, 15)
            VStack(alignment: .leading, spacing: 12) {
                ImageUploadButton(photoName: $photoName, onImageData: { photoData = $0 })
                Text("For \(recipe.title)").font(.system(size: 15, weight: .medium, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                Text("My Rating").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { value in
                        Button { rating = value } label: {
                            Image(systemName: value <= rating ? "star.fill" : "star")
                                .font(.system(size: 34))
                                .foregroundStyle(value <= rating ? RecipeStyle.gold : RecipeStyle.brown.opacity(0.35))
                                .frame(width: 42, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Rate \(value) stars")
                        .accessibilityValue(value == rating ? "Selected" : "Not selected")
                    }
                }
                Text("Details").font(.system(size: 18, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                TextEditor(text: $details).font(.system(size: 13)).frame(height: 100).overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown, lineWidth: 1))
                Spacer(minLength: 0)
            }.padding(.horizontal, 40)
            HStack(spacing: 12) {
                Button(action: close) { Text("Save Draft").font(.system(size: 14, design: .serif)).foregroundStyle(RecipeStyle.green).frame(maxWidth: .infinity).frame(height: 38).overlay(Rectangle().stroke(RecipeStyle.green, lineWidth: 1)) }.buttonStyle(.plain)
                Button { submit(rating, details, photoData) } label: { Text("Post Review").font(.system(size: 14, design: .serif)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 38).background(RecipeStyle.green).opacity(rating == 0 ? 0.5 : 1) }.buttonStyle(.plain).disabled(rating == 0)
            }.padding(.horizontal, 40).padding(.bottom, 12)
        }.background(.white)
    }
}

private struct ImageUploadButton: View {
    @Binding var photoName: String
    var onImageData: ((Data) -> Void)? = nil
    var iconName: String? = nil
    @State private var showingPicker = false
    var body: some View {
        Button { showingPicker = true } label: {
            Label {
                Text(photoName.isEmpty ? "Upload Image" : photoName)
            } icon: {
                if let iconName { Image(iconName).resizable().scaledToFit().frame(width: 12, height: 12) }
                else { Image(systemName: "photo") }
            }
            .font(.system(size: 14, design: .serif)).foregroundStyle(.white)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(RecipeStyle.brown, in: RoundedRectangle(cornerRadius: 5))
        }.buttonStyle(.plain)
        .fileImporter(isPresented: $showingPicker, allowedContentTypes: [.image]) { result in
            if case let .success(url) = result {
                photoName = url.lastPathComponent
                let accessGranted = url.startAccessingSecurityScopedResource()
                defer { if accessGranted { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) { onImageData?(data) }
            }
        }
    }
}

private func labeledField(_ title: String, text: Binding<String>, placeholder: String, multiline: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 5) {
        Text(title).font(.system(size: 18, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
        if multiline { TextEditor(text: text).font(.system(size: 12)).frame(height: 56).overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown, lineWidth: 0.8)) }
        else { TextField(placeholder, text: text).font(.system(size: 12)).textFieldStyle(.plain).padding(7).overlay(RoundedRectangle(cornerRadius: 5).stroke(RecipeStyle.brown, lineWidth: 0.8)) }
    }
}

private struct BookmarksScreen: View {
    let savedRecipes: [Recipe]
    let listRecipes: [Recipe]
    @Binding var showList: Bool
    let extraLists: [String]
    let createList: (String) -> Void
    let openRecipe: (Recipe) -> Void
    let openFullRecipe: (Recipe) -> Void
    @State private var showingCreateList = false
    @State private var newListName = ""

    private var recentRecipes: [Recipe] {
        ["ramen", "pancakes"].compactMap { id in savedRecipes.first { $0.id == id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                if showList {
                    Button { showList = false } label: { Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold)).foregroundStyle(RecipeStyle.brown).frame(width: 28, height: 32) }.buttonStyle(.plain).accessibilityLabel("Back to bookmarks")
                } else { Color.clear.frame(width: 28, height: 32) }
                Spacer()
                Text(showList ? "Your Lists" : "Bookmarks").font(.system(size: 34, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                Spacer()
                Color.clear.frame(width: 28, height: 32)
            }.padding(.bottom, 28)
            if showList { listContent } else { bookmarkContent }
        }
        .padding(.horizontal, 28).padding(.top, 40).padding(.bottom, 20)
        .frame(maxWidth: 402, minHeight: 758, alignment: .topLeading).frame(maxWidth: .infinity, alignment: .top).background(.white)
        .alert("Create a New List", isPresented: $showingCreateList) {
            TextField("List name", text: $newListName)
            Button("Create") {
                let name = newListName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { createList(name) }
                newListName = ""
            }
            Button("Cancel", role: .cancel) { newListName = "" }
        } message: { Text("Give your saved recipes a name.") }
    }

    private var bookmarkContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Your recent saved recipes").font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(.black).padding(.bottom, 12)
            HStack(alignment: .top, spacing: 16) { ForEach(recentRecipes) { recipe in recentCard(recipe) } }
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Your Lists").font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(.black).padding(.top, 26).padding(.bottom, 12)
            HStack(alignment: .top, spacing: 12) {
                Button { showList = true } label: { weekendVibesCard }.buttonStyle(.plain).accessibilityLabel("Open Weekend Vibes list, four items")
                ForEach(extraLists, id: \.self) { name in Button { showList = true } label: { extraListCard(name) }.buttonStyle(.plain) }
            }
            HStack { Spacer(); createListButton }.padding(.top, 22)
        }
    }

    private func recentCard(_ recipe: Recipe) -> some View {
        Button { openRecipe(recipe) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 3) {
                    Text(recipe.title).font(.system(size: 15, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).frame(height: 38, alignment: .topLeading)
                    Image(systemName: "bookmark.fill").font(.system(size: 12)).foregroundStyle(RecipeStyle.brown).padding(.top, 2)
                }
                Image(recipe.id == "ramen" ? "BookmarkRamen" : "BookmarkPancakes").resizable().scaledToFill().frame(height: 90).frame(maxWidth: .infinity).clipped().overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 0.8))
            }
            .padding(11).frame(maxWidth: .infinity, alignment: .leading).frame(height: 165).background(.white).overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 0.8))
        }.buttonStyle(.plain)
    }

    private var weekendVibesCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                collageImage("BookmarkPizza"); collageImage("BookmarkChickenPlate"); collageImage("BookmarkChickenPasta"); collageImage("BookmarkOnionRings")
            }
            Text("Weekend Vibes").font(.system(size: 11, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1)
            Text("4 Items").font(.system(size: 10, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
        }.padding(10).frame(width: 167, height: 182, alignment: .topLeading).background(Color(red: 0.95, green: 0.93, blue: 0.91)).overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 0.8))
    }

    private func extraListCard(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Image("BookmarkPizza").resizable().scaledToFill().frame(width: 132, height: 130).clipped().clipShape(RoundedRectangle(cornerRadius: 8))
            Text(name).font(.system(size: 11, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1)
            Text("0 Items").font(.system(size: 10, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
        }.padding(10).frame(width: 151, height: 182, alignment: .topLeading).background(Color(red: 0.95, green: 0.93, blue: 0.91)).overlay(Rectangle().stroke(RecipeStyle.brown, lineWidth: 0.8))
    }

    private func collageImage(_ name: String) -> some View {
        Image(name).resizable().scaledToFill().frame(height: 62.5).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(RecipeStyle.brown, lineWidth: 0.7))
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Weekend Vibes").font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(.black).padding(.bottom, 15)
            Text("Your Lists (4)").font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(.black).padding(.bottom, 6)
            ForEach(listRecipes) { recipe in
                HStack(alignment: .top, spacing: 28) {
                    VStack(spacing: 6) {
                        Button { openRecipe(recipe) } label: { Image(recipe.image).resizable().scaledToFill().frame(width: 120, height: 107).clipped().clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(RecipeStyle.brown, lineWidth: 0.8)) }.buttonStyle(.plain)
                        Text(recipe.title).font(.system(size: 15, weight: .regular, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).multilineTextAlignment(.center).frame(width: 128)
                    }.frame(width: 120)
                    VStack(alignment: .leading, spacing: 10) {
                        Button { openFullRecipe(recipe) } label: { Text("View Full Recipe").font(.system(size: 13, weight: .regular, design: .serif)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 30).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 2)) }.buttonStyle(.plain)
                        Text("Notes: \(notes(for: recipe, index: listRecipes.firstIndex(where: { $0.id == recipe.id }) ?? 0))").font(.system(size: 15, weight: .regular, design: .serif)).foregroundStyle(.black).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.padding(.bottom, 17)
            }
            HStack { Spacer(); createListButton }.padding(.top, 10)
        }
    }

    private func notes(for recipe: Recipe, index: Int) -> String {
        switch recipe.id {
        case "pizza": return "Easy to make, can be done anytime"
        case "chicken-pasta": return "Very tasteful for a Saturday evening"
        case "onion-rings": return "Great and easy to make recipe"
        default: return ["A family favorite", "Perfect for sharing"][index % 2]
        }
    }

    private var createListButton: some View {
        Button { showingCreateList = true } label: { Text("+ Create a New List").font(.system(size: 14, weight: .regular, design: .serif)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 30).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 5)) }.buttonStyle(.plain)
    }
}

private struct FilterPanel: View {
    @Binding var includeIngredient: String
    @Binding var maxTime: String
    @Binding var taste: String
    @Binding var budget: String
    @Binding var experience: String
    @Binding var avoid: String
    let close: () -> Void
    let reset: () -> Void
    let apply: () -> Void
    @State private var expanded = ""
    private let brown = RecipeStyle.darkBrown
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Filters").font(.system(size: 22, weight: .bold, design: .serif)).foregroundStyle(brown)
                Spacer()
                Button("Reset", action: reset).font(.system(size: 13, weight: .medium)).foregroundStyle(RecipeStyle.green).buttonStyle(.plain)
                Button(action: close) { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(width: 28, height: 28).background(RecipeStyle.cream, in: Circle()) }.buttonStyle(.plain).padding(.leading, 8).accessibilityLabel("Close filters")
            }.padding(.bottom, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    section("Ingredients to include") {
                        dropdown("Select ingredient", value: includeIngredient, options: ["Eggs", "Milk", "Ramen"], key: "include") { includeIngredient = $0 }
                        if !includeIngredient.isEmpty { Text(includeIngredient).font(.system(size: 12, weight: .medium)).padding(.horizontal, 10).padding(.vertical, 6).background(RecipeStyle.cream, in: Capsule()) }
                    }
                    section("How much time do you have?") { dropdown("Any time", value: maxTime, options: ["Any time", "Under 15 min", "Under 30 min"], key: "time") { maxTime = $0 } }
                    section("Preferred food taste") { dropdown("No preference", value: taste, options: ["No preference", "Savory", "Sweet", "Spicy"], key: "taste") { taste = $0 } }
                    section("Budget per serving") {
                        HStack { Text("$").foregroundStyle(.secondary); TextField("Enter amount", text: $budget).textFieldStyle(.plain) }.padding(11).background(.white, in: RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(RecipeStyle.line, lineWidth: 1))
                    }
                    section("Cooking experience") {
                        HStack(spacing: 0) { ForEach(["Beginner", "Intermediate", "Advanced"], id: \.self) { item in Button { experience = item } label: { Text(item).font(.system(size: 11, weight: experience == item ? .semibold : .regular)).foregroundStyle(experience == item ? .white : brown).frame(maxWidth: .infinity).padding(.vertical, 9).background(experience == item ? RecipeStyle.brown : .clear, in: RoundedRectangle(cornerRadius: 7)) }.buttonStyle(.plain) } }.padding(3).background(RecipeStyle.cream, in: RoundedRectangle(cornerRadius: 9))
                    }
                    section("Ingredients to avoid") { dropdown("Select ingredient", value: avoid, options: ["Eggs", "Milk", "Ramen"], key: "avoid") { avoid = $0 } }
                }.padding(.bottom, 12)
            }
            Button(action: apply) { Text("Apply filters").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 13).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 9)) }.buttonStyle(.plain).padding(.top, 10)
        }
        .padding(18).frame(maxWidth: 390, maxHeight: 650).background(.white, in: RoundedRectangle(cornerRadius: 16)).shadow(color: .black.opacity(0.22), radius: 24, y: 10).padding(.horizontal, 22)
    }
    @ViewBuilder private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { VStack(alignment: .leading, spacing: 8) { Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(brown); content() } }
    @ViewBuilder private func dropdown(_ placeholder: String, value: String, options: [String], key: String, select: @escaping (String) -> Void) -> some View {
        VStack(spacing: 0) {
            Button { expanded = expanded == key ? "" : key } label: { HStack { Text(value.isEmpty ? placeholder : value).foregroundStyle(value.isEmpty ? .secondary : brown); Spacer(); Image(systemName: expanded == key ? "chevron.up" : "chevron.down").foregroundStyle(.secondary) }.font(.system(size: 12)).padding(11).background(.white, in: RoundedRectangle(cornerRadius: expanded == key ? 8 : 8)) }.buttonStyle(.plain).overlay(RoundedRectangle(cornerRadius: 8).stroke(RecipeStyle.line, lineWidth: 1))
            if expanded == key { VStack(spacing: 0) { ForEach(options, id: \.self) { option in Button { select(option == "Any time" || option == "No preference" ? option : option); expanded = "" } label: { HStack { Text(option).foregroundStyle(brown); Spacer(); if value == option { Image(systemName: "checkmark").foregroundStyle(RecipeStyle.green) } }.font(.system(size: 12)).padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading).background(.white) }.buttonStyle(.plain) } }.overlay(RoundedRectangle(cornerRadius: 8).stroke(RecipeStyle.line, lineWidth: 1)).clipShape(RoundedRectangle(cornerRadius: 8)).padding(.top, 4) }
        }
    }
}

private struct RecipeDetail: View {
    let recipe: Recipe
    let submittedReviews: [UserReview]
    @Binding var tab: String
    let close: () -> Void
    let viewFullRecipe: () -> Void
    let addReview: () -> Void
    @State private var isBookmarked = true
    private var recipeReviews: [UserReview] { submittedReviews.filter { $0.recipe.id == recipe.id } }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: close) { Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(RecipeStyle.darkBrown) }.buttonStyle(.plain).accessibilityLabel("Back to recipes")
                Spacer()
                Text(recipe.title).font(.system(size: 18, weight: .bold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown).lineLimit(1)
                Spacer()
                Button(action: close) { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(width: 27, height: 27).background(RecipeStyle.cream, in: Circle()) }.buttonStyle(.plain).accessibilityLabel("Close recipe")
            }.padding(15)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Image(recipe.image).resizable().scaledToFill().frame(height: 170).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 11))
                    if recipe.id == "pizza" {
                        HStack {
                            Button { isBookmarked.toggle() } label: { Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark").font(.system(size: 18)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 30, height: 30) }.buttonStyle(.plain).accessibilityLabel(isBookmarked ? "Remove bookmark" : "Save recipe")
                            ShareLink(item: recipe.title) { Image(systemName: "square.and.arrow.up").font(.system(size: 18)).foregroundStyle(RecipeStyle.darkBrown).frame(width: 30, height: 30) }
                            Spacer()
                            Button(action: addReview) { Text("Add My Review").font(.system(size: 13, weight: .medium, design: .serif)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 30).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 5)) }.buttonStyle(.plain)
                        }
                    }
                    Text(recipe.title).font(.system(size: 23, weight: .bold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                    HStack(spacing: 5) { Image(systemName: "star.fill").foregroundStyle(RecipeStyle.gold); Text(recipe.rating).fontWeight(.semibold); Text("(\(recipe.reviews) reviews)").foregroundStyle(.secondary) }.font(.system(size: 12))
                    HStack(spacing: 0) {
                        ForEach(["Details", "Reviews"], id: \.self) { item in
                            Button { tab = item } label: {
                                Text(item)
                                    .font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                                    .foregroundStyle(tab == item ? RecipeStyle.green : .secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .overlay(alignment: .bottom) {
                                        if tab == item { RecipeStyle.green.frame(height: 2) }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .overlay(alignment: .bottom) { RecipeStyle.line.frame(height: 1) }
                    if tab == "Details" {
                        HStack(spacing: 0) {
                            stat("Prep", recipe.prepTime ?? "—")
                            stat("Cook", recipe.cookTime ?? "—")
                            stat("Total", recipe.time)
                        }.padding(.vertical, 4)
                        if let details = recipe.customDetails, !details.isEmpty {
                            Text(details).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        group("Ingredients") { Text("• " + recipe.ingredients.joined(separator: "\n• ")).font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown).fixedSize(horizontal: false, vertical: true) }
                        if !recipe.customKitchenware.isEmpty {
                            group("Kitchenware") { Text(recipe.customKitchenware.joined(separator: "  ·  ")).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                        }
                        if let steps = recipe.customSteps, !steps.isEmpty {
                            group("Steps") { Text(steps).font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown).fixedSize(horizontal: false, vertical: true) }
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Reviews").font(.system(size: 18, weight: .semibold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown)
                                Spacer()
                                Text("\(recipe.reviews + recipeReviews.count) total")
                                    .font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            HStack(spacing: 6) {
                                Image(systemName: "star.fill").foregroundStyle(RecipeStyle.gold)
                                Text(recipe.rating).fontWeight(.semibold).foregroundStyle(RecipeStyle.darkBrown)
                                Text("average rating").foregroundStyle(.secondary)
                            }.font(.system(size: 12))
                            Button(action: addReview) {
                                Label("Write a review", systemImage: "plus")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain)
                            if recipeReviews.isEmpty {
                                Text("Be the first to share a review in the app.")
                                    .font(.system(size: 12)).foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                    .background(RecipeStyle.cream, in: RoundedRectangle(cornerRadius: 8))
                            } else {
                                ForEach(recipeReviews) { review in
                                    VStack(alignment: .leading, spacing: 7) {
                                        HStack(spacing: 2) {
                                            ForEach(1...5, id: \.self) { star in
                                                Image(systemName: star <= review.rating ? "star.fill" : "star")
                                                    .font(.system(size: 11)).foregroundStyle(RecipeStyle.gold)
                                            }
                                            Spacer()
                                            Text("You").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                                        }
                                        Text(review.details.isEmpty ? "Rated \(review.rating) out of 5" : review.details)
                                            .font(.system(size: 12)).foregroundStyle(RecipeStyle.darkBrown)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                    .background(RecipeStyle.cream, in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                    }
                    Button(action: viewFullRecipe) { Text("View Full Recipe").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 12).background(RecipeStyle.green, in: RoundedRectangle(cornerRadius: 9)) }.buttonStyle(.plain)
                }.padding(.horizontal, 16).padding(.bottom, 18)
            }
        }
        .frame(maxWidth: 430, maxHeight: 720).background(.white, in: RoundedRectangle(cornerRadius: 16)).shadow(color: .black.opacity(0.22), radius: 24, y: 10).padding(.horizontal, 22)
    }
    private func stat(_ label: String, _ value: String) -> some View { VStack(spacing: 4) { Text(label).font(.system(size: 11)).foregroundStyle(.secondary); Text(value).font(.system(size: 13, weight: .semibold)).foregroundStyle(RecipeStyle.darkBrown) }.frame(maxWidth: .infinity) }
    @ViewBuilder private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { VStack(alignment: .leading, spacing: 8) { Text(title).font(.system(size: 15, weight: .semibold, design: .serif)).foregroundStyle(RecipeStyle.darkBrown); content() }.frame(maxWidth: .infinity, alignment: .leading) }
}

