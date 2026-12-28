//
//  MainTabBarController.swift
//  Pitaya
//
//  Created by Eric Lin on 2022/10/14.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit

/// TabBar Tag
///  - frontPage: 探索
///  - mapSearch: 地圖搜尋
///  - collections: 收藏
///  - About: 設定
enum AppTag: Int {
    case frontPage = 0
    case mapSearch
    case collections
    case settings
}

class MainTabBarController: UITabBarController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // TabBarStyle設定
        if #available(iOS 15.0, *) {
            let tabbarAppearance = UITabBarAppearance()
            tabbarAppearance.backgroundColor = UIColor.sageGreen

            tabbarAppearance.stackedLayoutAppearance.normal.iconColor = .white //未選中
            tabbarAppearance.stackedLayoutAppearance.normal.titleTextAttributes = [
                .foregroundColor: UIColor.white,
                .font: UIFont.boldSystemFont(ofSize: 14) ]

            tabbarAppearance.stackedLayoutAppearance.selected.iconColor = .orangeRed //選中
            tabbarAppearance.stackedLayoutAppearance.selected.titleTextAttributes = [
                .foregroundColor: UIColor.orangeRed,
                .font: UIFont.boldSystemFont(ofSize: 14) ]

            UITabBar.appearance().scrollEdgeAppearance = tabbarAppearance
            UITabBar.appearance().standardAppearance = tabbarAppearance

        } else {
            UITabBar.appearance().tintColor = UIColor.orangeRed
            UITabBar.appearance().unselectedItemTintColor = UIColor.white //未選中
            UITabBar.appearance().barTintColor = UIColor.sageGreen
            UITabBar.appearance().backgroundColor = UIColor.sageGreen
        }
        
        self.setUpChildViewControllers()
    }
    
    // 初始化 TabBar
    private func setUpChildViewControllers() {
        // 探索
        let frontPageViewModel = HMExploreViewModel()
        let firstViewController = HMExploreViewController(viewModel: frontPageViewModel)
        self.addChildViewController(childController: firstViewController,
                                    title: "探索",
                                    image: "ic_tab-explore",
                                    tag: .frontPage)
        
        // 地圖搜尋
        let mapViewModel = MapSearchViewModel(entry: .explore)
        let mapViewController = MapSearchViewController(viewModel: mapViewModel)
        self.addChildViewController(childController: mapViewController,
                                    title: "地圖搜尋",
                                    image: "ic_tab-map",
                                    tag: .mapSearch)
        
        // 收藏頁
        let vm = CollectionsViewModel(realmManager: RealmManager.shard)
        let secondViewController = CollectionsViewController(viewModel: vm)
        self.addChildViewController(childController: secondViewController,
                                    title: "收藏",
                                    image: "ic_tab-favorites",
                                    tag: .collections)
        
        // 設定頁
        let viewModel = HMSettingsViewModel()
        let thirdViewController = HMSettingsViewController(viewModel: viewModel)
        self.addChildViewController(childController: thirdViewController,
                                    title: "設定",
                                    image: "ic_tab-settings",
                                    tag: .settings)
    }
    
    // 初始化 Navigation
    private func addChildViewController(childController: UIViewController,
                                        title: String,
                                        image: String,
                                        tag: AppTag) {
        
        childController.tabBarItem.title = title
        childController.tabBarItem.image = UIImage.init(named: image)
        childController.tabBarItem.tag = tag.rawValue
    
        let navigationController = UINavigationController(rootViewController: childController)
        
        self.addChild(navigationController)
    }
}


