//
//  SAMicphonePermission.swift
//  talkodFrontend
//
//  Created by App開發部-林則佑[Eric.Lin] on 2026/3/16.
//

import AVFAudio

extension HMPermission {
    
    static var micphoneLibrary: HMMicphonePermission {
        return HMMicphonePermission()
    }
}

class HMMicphonePermission: HMPermission {
    override var kind: Kind {
        .micphone
    }
    
    override var status: Status {
        let recordPermission = AVAudioApplication.shared.recordPermission
        switch recordPermission {
        case .granted:
            return .authorized
        case .denied:
            return .denied
        case .undetermined:
            return .notDetermined
        @unknown default:
            return .notSupported
        }
    }
    
    override func request(completion: @escaping (Status) -> Void) {
        AVAudioApplication.requestRecordPermission { _ in
            DispatchQueue.main.async {
                completion(self.status)
            }
        }
    }
}
