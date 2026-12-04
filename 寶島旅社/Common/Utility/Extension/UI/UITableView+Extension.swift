//
//  UITableView+Extension.swift
//  寶島旅社
//
//  Created by Eric Lin on 2022/10/14.
//  Copyright © 2022 Eric Lin. All rights reserved.
//

import UIKit
import ObjectiveC

extension UITableView {

    /// 執行 TableView 更新動作並強制停用動畫效果。不希望使用者察覺 Cell 重新計算高度的場景
    /// - Parameter updates: 包含呼叫 reloadRows 或其他更新邏輯的閉包 (Closure)
    func performUpdatesWithoutAnimation(_ updates: () -> Void) {
        let animationsEnabled = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(false)
        self.beginUpdates()
        updates()
        self.endUpdates()
        UIView.setAnimationsEnabled(animationsEnabled)
    }
}

// MARK: - 自動註冊 Cell
extension UITableView {
    
    private static var registeredCellsKey: UInt8 = 0
    
    /// 已註冊 Cell 的 identifier 集合（綁定在實例上，隨 tableView 釋放自動清除）
    private var registeredCellIdentifiers: Set<String> {
        get {
            objc_getAssociatedObject(self, &UITableView.registeredCellsKey) as? Set<String> ?? []
        }
        set {
            objc_setAssociatedObject(self, &UITableView.registeredCellsKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
    
    /// 檢查指定 identifier 是否已在此 TableView 完成註冊
    /// - Parameter identifier: Cell 的重用識別碼
    /// - Returns: 已註冊回傳 true，尚未註冊回傳 false
    private func isRegistered(_ identifier: String) -> Bool {
        return self.registeredCellIdentifiers.contains(identifier)
    }
    
    /// 將指定 identifier 標記為已在此 TableView 完成註冊
    /// - Parameter identifier: Cell 的重用識別碼
    private func markAsRegistered(_ identifier: String) {
        self.registeredCellIdentifiers.insert(identifier)
    }
    
    /// 自動識別並取得 UITableViewCell。
    /// - Parameters:
    ///   - cellClass: 目標 Cell
    ///   - indexPath: TableView 目前配置的索引路徑
    /// - Returns: 已完成註冊並實例化的 UITableViewCell
    func cellAutoIdentifier(_ cellClass: AnyClass, indexPath: IndexPath) -> UITableViewCell {
        let identifier = String(describing: cellClass)
        return self.autoAdd_dequeueReusableCell(withIdentifier: identifier, for: indexPath, cellClass: cellClass)
    }
    
    /// 自動識別並取得 UITableViewHeaderFooterView。
    /// - Parameter cellClass: 目標HeaderFooterView
    /// - Returns: 已完成註冊並實例化的 UITableViewHeaderFooterView
    func headerReuseNibIdentifier(_ cellClass: AnyClass) -> UITableViewHeaderFooterView? {
        let identifier = String(describing: cellClass)
        return self.autoAdd_dequeueReusableHeaderFooter(withIdentifier: identifier, viewClass: cellClass)
    }
    
    /// 確保 Cell 已註冊並回傳識別碼；供 Skeleton 等自行 dequeue 的資料源使用。
    /// 此方法不建立或 dequeue Cell，可在骨架首次載入時安全呼叫。
    @discardableResult
    func registerCellAutoIdentifier(_ cellClass: AnyClass) -> String {
        let identifier = String(describing: cellClass)
        if !self.isRegistered(identifier) {
            let bundle = Bundle(for: cellClass)
            if bundle.path(forResource: identifier, ofType: "nib") != nil {
                self.register(UINib(nibName: identifier, bundle: bundle), forCellReuseIdentifier: identifier)
            } else {
                self.register(cellClass, forCellReuseIdentifier: identifier)
            }
            self.markAsRegistered(identifier)
        }
        return identifier
    }

    /// 共用註冊流程後取得 Cell。
    private func autoAdd_dequeueReusableCell(withIdentifier identifier: String, for indexPath: IndexPath, cellClass: AnyClass) -> UITableViewCell {
        let registeredIdentifier = self.registerCellAutoIdentifier(cellClass)
        return self.dequeueReusableCell(withIdentifier: registeredIdentifier, for: indexPath)
    }

    /// 自動註冊（相容 Nib 與 Pure Code）並取得 HeaderFooter
    private func autoAdd_dequeueReusableHeaderFooter(withIdentifier identifier: String, viewClass: AnyClass) -> UITableViewHeaderFooterView? {
        if !self.isRegistered(identifier) {
            if Bundle.main.path(forResource: identifier, ofType: "nib") != nil {
                // 存在 Nib，使用 Nib 註冊
                let nib = UINib(nibName: identifier, bundle: nil)
                self.register(nib, forHeaderFooterViewReuseIdentifier: identifier)
            } else {
                // 不存在 Nib，視為 Pure Code，使用 Class 註冊
                self.register(viewClass, forHeaderFooterViewReuseIdentifier: identifier)
            }
            // 標記為已註冊，避免重複執行
            self.markAsRegistered(identifier)
        }
        
        return self.dequeueReusableHeaderFooterView(withIdentifier: identifier)
    }
}
