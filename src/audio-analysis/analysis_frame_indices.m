function idx = analysis_frame_indices(numAvailableSamples, fsHz)
%ANALYSIS_FRAME_INDICES Return the common one-second frame from 2 to 3 s.
frameLength = round(fsHz);
firstSample = round(2 * fsHz) + 1;
lastSample = firstSample + frameLength - 1;
if lastSample > numAvailableSamples
    error('EE301FZ:AnalysisFrameTooShort', 'Aligned audio must cover the full 2 to 3 s analysis frame.');
end
idx = firstSample:lastSample;
end
