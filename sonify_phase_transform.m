function sonify_phase_transform()
    % SONIFY_PHASE_TRANSFORM Compares and sonifies gradual vs. bursty phase
    % transformation (X from 0 to 1):
    %   - Smooth diffusive progression vs. stepped bursty progression
    %   - Burst events trigger soft plucked/bell ticks scaled by burst size

    rng(7, 'twister');
    fs = 22050;
    durationSec = 4.0;
    nSteps = 160;
    u = linspace(0, 1, nSteps + 1);

    % 1. Diffusive transformation: smooth sigmoidal curve
    xSmooth = 1 ./ (1 + exp(-10 * (u - 0.5)));
    xSmooth = (xSmooth - xSmooth(1)) / (xSmooth(end) - xSmooth(1));

    % 2. Bursty (martensitic-like) transformation: discrete burst increments
    rawBursts = zeros(1, nSteps);
    activeWindow = (u(1:end-1) >= 0.2) & (u(1:end-1) <= 0.85);
    burstOccur = activeWindow & (rand(1, nSteps) < 0.22);
    rawBursts(burstOccur) = exprnd(1.0, 1, sum(burstOccur)) + 0.2;

    % Add small baseline so total X still reaches 1.0 smoothly
    if sum(rawBursts) > 0
        burstShare = 0.80;
        xBurstInc = burstShare * (rawBursts / sum(rawBursts)) + (1 - burstShare) / nSteps;
    else
        xBurstInc = ones(1, nSteps) / nSteps;
    end
    xBurst = [0, cumsum(xBurstInc)];

    % Choose which curve to sonify ('smooth' or 'burst')
    mode = 'burst';
    if strcmp(mode, 'smooth')
        xCurve = xSmooth;
        burstSteps = [];
        burstWeights = [];
    else
        xCurve = xBurst;
        dx = diff(xBurst);
        medStep = median(dx(dx > 0));
        burstSteps = find(dx > 2.2 * medStep);
        burstWeights = min(1.0, dx(burstSteps) / max(dx));
    end

    % Build audio signal
    nSamples = round(durationSec * fs);
    axisNorm = linspace(1, nSteps + 1, nSamples)';
    xInterp = interp1(1:(nSteps+1), xCurve, axisNorm, 'linear');

    % Pitch climbs from 220 Hz to 528 Hz as phase fraction X increases
    fTone = 220 + 308 * xInterp;
    sig = 0.55 * sin(2 * pi * cumsum(fTone) / fs);

    % Add soft resonant ticks on bursts
    tickLen = round(0.035 * fs);
    tTick = (0:tickLen-1)' / fs;
    for k = 1:numel(burstSteps)
        stepIdx = burstSteps(k);
        pos = round((stepIdx / nSteps) * (nSamples - tickLen - 1)) + 1;
        pos = max(1, min(nSamples - tickLen, pos));
        fTick = 660 + 440 * xCurve(stepIdx + 1);
        tickWave = (0.35 + 0.65 * burstWeights(k)) * exp(-tTick / 0.008) .* sin(2 * pi * fTick * tTick);
        sig(pos:pos+tickLen-1) = sig(pos:pos+tickLen-1) + tickWave;
    end

    % Fade and normalize
    fadeN = round(0.02 * fs);
    sig(1:fadeN) = sig(1:fadeN) .* linspace(0, 1, fadeN)';
    sig(end-fadeN+1:end) = sig(end-fadeN+1:end) .* linspace(1, 0, fadeN)';
    sig = 0.85 * (sig / max(abs(sig)));

    % Plot both transformation profiles
    figure('Name', 'Phase Transformation Sonification', 'Color', 'w');
    plot(u, xSmooth, 'LineWidth', 2.2, 'DisplayName', 'Diffusive (Smooth)');
    hold on;
    stairs(u, xBurst, 'LineWidth', 2.0, 'DisplayName', 'Bursty / Martensitic');
    if ~isempty(burstSteps)
        plot(u(burstSteps + 1), xBurst(burstSteps + 1), 'ko', 'MarkerFaceColor', 'y', ...
            'DisplayName', 'Detected Burst');
    end
    grid on;
    xlabel('Normalized Time / Cooling Progress u');
    ylabel('Transformed Fraction X');
    title(sprintf('Phase Transformation Profiles (Audio mode: %s)', mode));
    legend('Location', 'northwest');

    sound(sig, fs);
end