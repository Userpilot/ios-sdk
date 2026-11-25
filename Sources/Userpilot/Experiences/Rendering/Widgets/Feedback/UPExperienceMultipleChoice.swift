//
//  UPExperienceMultipleChoice.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The choice rows of a multiple-choice survey question, including the Other row and its field.
//

import SwiftUI

/// Single- or multiple-choice rows; a chosen Other row becomes the field its answer is typed in.
internal struct UPExperienceMultipleChoice: View {
    let state: ExperienceRenderState
    @ObservedObject var answerModel: SurveyAnswerModel
    let step: SurveyStep
    @SwiftUI.Environment(\.experienceStyle) private var style

    private var answer: SurveyAnswerState { answerModel.value }

    var body: some View {
        VStack(spacing: UPExperienceLayout.choiceSpacing) {
            ForEach((step.metadata?.choices ?? []).indices, id: \.self) { index in
                choiceButton(index, title: step.metadata?.choices?[index].value ?? "")
            }
            // "Other" takes the index after the last authored choice; once picked, its row is where the answer is
            // typed.
            if step.metadata?.otherChoice?.enabled == true {
                let other = step.metadata?.choices?.count ?? 0
                if answer.selectedChoices.contains(other) {
                    otherField(other)
                } else {
                    choiceButton(other, title: "Other")
                }
            }
        }
    }

    private func choiceButton(_ index: Int, title: String) -> some View {
        let selected = answer.selectedChoices.contains(index)
        return Button(
            action: { toggleChoice(index) },
            label: {
                choiceRow(selected) {
                    // Decorative: VoiceOver gets the selected trait instead.
                    Image(systemName: choiceIcon(selected))
                        .foregroundColor(Color(selected ? style.primary : style.secondaryText))
                        .accessibility(hidden: true)
                    UPExperienceText(text: title, size: UPExperienceLayout.bodySize)
                }
            }
        )
        .buttonStyle(PlainButtonStyle())
        .accessibility(addTraits: selected ? .isSelected : [])
    }

    /// The picked Other row: its mark unpicks it, and the field takes the title's place and opens the keyboard.
    /// In a list survey its Return moves on to the page's next one-line input (`ExperienceRenderState.returnKey`).
    private func otherField(_ index: Int) -> some View {
        let key = SurveyInputKey(questionID: step.id, isOther: true)
        return choiceRow(true) {
            Button(action: { toggleChoice(index) }, label: {
                Image(systemName: choiceIcon(true)).foregroundColor(Color(style.primary))
            })
            .buttonStyle(PlainButtonStyle())
            .accessibility(label: Text("Other"))
            .accessibility(addTraits: .isSelected)
            UPExperienceTextField(
                text: SwiftUI.Binding(
                    get: { answerModel.value.otherText },
                    set: { value in state.updateText(for: step) { $0.otherText = value } }),
                placeholder: step.metadata?.otherChoice?.placeholder ?? "",
                focusesOnAppear: true, focused: answerModel.focusRequest == key,
                returnKey: { state.returnKey(for: key) }, onFocus: { answerModel.focusRequest = nil },
                onReturn: { state.focusInput(after: key) })
        }
    }

    private func toggleChoice(_ index: Int) {
        state.updateAnswer(for: step) { $0.toggleChoice(index, for: step) }
    }

    /// A bordered choice row: the primary color marks the chosen ones.
    private func choiceRow<Content: View>(_ selected: Bool, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: UPExperienceLayout.inputPadding, content: content)
            .padding(UPExperienceLayout.inputPadding)
            .frame(maxWidth: .infinity, minHeight: UPExperienceLayout.choiceMinHeight)
            .background(Color(style.primary).opacity(selected ? 0.1 : 0))
            .overlay(
                RoundedRectangle(cornerRadius: UPExperienceLayout.fieldCornerRadius)
                    .stroke(Color(selected ? style.primary : style.secondaryText), lineWidth: 1))
    }

    /// Checkboxes for multi-select, radio buttons for single-select.
    private func choiceIcon(_ selected: Bool) -> String {
        if step.metadata?.isMultiSelect == true { return selected ? "checkmark.square.fill" : "square" }
        return selected ? "largecircle.fill.circle" : "circle"
    }
}
